//
//  DownloadStore.swift
//  Reynard
//
//  Created by Minh Ton on 2/4/26.
//

import Foundation
import UniformTypeIdentifiers
import MobileCoreServices

struct DownloadStoreSummary {
    let activeCount: Int
    let aggregateProgress: Float
    let hasUnviewedCompletedDownloads: Bool
    
    var showsToolbarButton: Bool {
        return activeCount > 0 || hasUnviewedCompletedDownloads
    }
}

struct DownloadStoreSnapshot {
    let items: [DownloadItemSnapshot]
}

nonisolated struct DownloadItemSnapshot {
    enum State: Equatable {
        case downloading
        case paused
        case cancelled
        case failed
        case completed
    }
    
    let id: UUID
    let fileName: String
    let fileURL: URL?
    let sourceURL: URL
    let mimeType: String?
    let state: State
    let canPause: Bool
    let fileExists: Bool
    let totalBytes: Int64?
    let downloadedBytes: Int64
    let bytesPerSecond: Int64
    let addedAt: Date
}

final class DownloadStore {
    static let shared = DownloadStore()
    
    enum PersistedDownloadState: String, Codable {
        case inProgress = "active"
        case paused
        case cancelled
        case completed
        case failed
    }
    
    struct PersistedDownloadEntry: Codable {
        let id: UUID
        let fileName: String
        let relativePath: String
        let sourceURLString: String
        let mimeType: String?
        let fileSize: Int64
        let addedAt: Date
        let isPrivate: Bool?
        let etag: String?
        var state: PersistedDownloadState?
        
        var effectiveState: PersistedDownloadState {
            return state ?? .completed
        }
        
        var isUnfinished: Bool {
            return effectiveState == .inProgress || effectiveState == .paused
        }
    }
    
    private struct StorageURLs {
        let downloadsDirectoryURL: URL
        let appDataDirectoryURL: URL
        let manifestFileURL: URL
        let manifestBackupFileURL: URL
    }
    
    private let fileManager: FileManager
    private let storage: StorageURLs
    /// False when the Documents or Application Support directory is missing;
    /// downloads are refused instead of crashing at launch.
    let storageIsAvailable: Bool
    private let stateQueue = DispatchQueue(label: "com.minh-ton.Reynard.DownloadStore.Queue", qos: .userInitiated)
    
    private var persistedDownloads: [PersistedDownloadEntry] = []
    private var unviewedDownloadInitiatorIDs: [UUID: UUID] = [:]
    
    // MARK: - Lifecycle
    
    init() {
        self.fileManager = .default
        
        let documentsDirectoryURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
        let applicationSupportDirectoryURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        self.storageIsAvailable = documentsDirectoryURL != nil && applicationSupportDirectoryURL != nil
        let fallbackDirectoryURL = fileManager.temporaryDirectory.appendingPathComponent("ReynardUnavailableStorage", isDirectory: true)
        
        let downloadsDirectoryURL = (documentsDirectoryURL ?? fallbackDirectoryURL).appendingPathComponent("Downloads", isDirectory: true)
        let appDataDirectoryURL = (applicationSupportDirectoryURL ?? fallbackDirectoryURL).appendingPathComponent("AppData", isDirectory: true)
        let manifestFileURL = appDataDirectoryURL.appendingPathComponent("DownloadStore", isDirectory: false)
        self.storage = StorageURLs(
            downloadsDirectoryURL: downloadsDirectoryURL,
            appDataDirectoryURL: appDataDirectoryURL,
            manifestFileURL: manifestFileURL,
            manifestBackupFileURL: appDataDirectoryURL.appendingPathComponent("DownloadStore.backup", isDirectory: false)
        )
        
        stateQueue.sync {
            self.prepareStorageLocked()
            self.loadPersistedDownloadsLocked()
        }
    }
    
    // MARK: - Downloads
    
    var unfinishedEntries: [PersistedDownloadEntry] {
        stateQueue.sync {
            persistedDownloads.filter(\.isUnfinished)
        }
    }
    
    func entry(id: UUID) -> PersistedDownloadEntry? {
        stateQueue.sync {
            persistedDownloads.first { $0.id == id }
        }
    }
    
    func save(_ entry: PersistedDownloadEntry) {
        stateQueue.sync {
            guard DownloadFileSafety.containedFileURL(
                forRelativePath: entry.relativePath,
                in: storage.downloadsDirectoryURL
            ) != nil else {
                return
            }
            if let index = persistedDownloads.firstIndex(where: { $0.id == entry.id }) {
                persistedDownloads[index] = entry
            } else {
                persistedDownloads.insert(entry, at: 0)
            }
            savePersistedDownloadsLocked()
        }
    }
    
    func existingFileURL(for url: String, etag: String?) -> URL? {
        stateQueue.sync {
            persistedDownloads
                .filter { $0.effectiveState == .completed && $0.sourceURLString == url && $0.etag == etag }
                .map(fileURL(for:))
                .last { fileManager.fileExists(atPath: $0.path) }
        }
    }
    
    func finishedItems() -> [DownloadItemSnapshot] {
        stateQueue.sync {
            persistedDownloads.compactMap { entry -> DownloadItemSnapshot? in
                guard !entry.isUnfinished else {
                    return nil
                }
                
                let fileURL = fileURL(for: entry)
                let isCompleted = entry.effectiveState == .completed
                let itemState: DownloadItemSnapshot.State
                if entry.effectiveState == .cancelled {
                    itemState = .cancelled
                } else if isCompleted {
                    itemState = .completed
                } else {
                    itemState = .failed
                }
                return DownloadItemSnapshot(
                    id: entry.id,
                    fileName: entry.fileName,
                    fileURL: isCompleted ? fileURL : nil,
                    sourceURL: URL(string: entry.sourceURLString) ?? storage.downloadsDirectoryURL,
                    mimeType: entry.mimeType,
                    state: itemState,
                    canPause: false,
                    fileExists: isCompleted && fileManager.fileExists(atPath: fileURL.path),
                    totalBytes: isCompleted ? entry.fileSize : nil,
                    downloadedBytes: isCompleted ? entry.fileSize : 0,
                    bytesPerSecond: 0,
                    addedAt: entry.addedAt
                )
            }
        }
    }
    
    func removeDownload(id: UUID) {
        stateQueue.async {
            guard let index = self.persistedDownloads.firstIndex(where: { $0.id == id }) else {
                return
            }
            
            let entry = self.persistedDownloads.remove(at: index)
            // Failed and cancelled records do not own a file; a later download
            // may already reuse that name.
            if entry.effectiveState == .completed,
               let fileURL = DownloadFileSafety.containedFileURL(
                   forRelativePath: entry.relativePath,
                   in: self.storage.downloadsDirectoryURL
               ) {
                try? self.fileManager.removeItem(at: fileURL)
            }
            
            self.savePersistedDownloadsLocked()
            self.postDidChange()
        }
    }
    
    func clearCompletedDownloadFiles(since startDate: Date? = nil) {
        stateQueue.async {
            // Only files this store recorded are removed; other files the user
            // keeps in Downloads (visible in the Files app) are left alone.
            let partition = DownloadCleanupPolicy.partition(
                self.persistedDownloads,
                since: startDate,
                addedAt: { $0.addedAt },
                isActive: { $0.isUnfinished }
            )
            self.persistedDownloads = partition.retained
            for entry in partition.removed where entry.effectiveState == .completed {
                if let fileURL = DownloadFileSafety.containedFileURL(
                    forRelativePath: entry.relativePath,
                    in: self.storage.downloadsDirectoryURL
                ) {
                    try? self.fileManager.removeItem(at: fileURL)
                }
            }
            
            self.savePersistedDownloadsLocked()
            self.postDidChange()
        }
    }
    
    // MARK: - Unviewed Downloads
    
    func markUnviewed(id: UUID, initiatorID: UUID) {
        stateQueue.sync {
            unviewedDownloadInitiatorIDs[id] = initiatorID
        }
    }
    
    func hasUnviewedDownloads(for initiatorID: UUID) -> Bool {
        stateQueue.sync {
            persistedDownloads.contains {
                unviewedDownloadInitiatorIDs[$0.id] == initiatorID
            }
        }
    }
    
    func markCompletedAsViewed() {
        stateQueue.async {
            guard !self.unviewedDownloadInitiatorIDs.isEmpty else {
                return
            }
            
            self.unviewedDownloadInitiatorIDs.removeAll()
            self.postDidChange()
        }
    }
    
    // MARK: - Persistence
    
    private func prepareStorageLocked() {
        guard storageIsAvailable else {
            return
        }
        try? fileManager.createDirectory(at: storage.downloadsDirectoryURL, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: storage.appDataDirectoryURL, withIntermediateDirectories: true)
        // No empty primary manifest is created before backup recovery runs.
    }
    
    private func loadPersistedDownloadsLocked() {
        guard storageIsAvailable else {
            return
        }
        let recovery = DownloadManifestRecovery.recover(
            primaryData: try? Data(contentsOf: storage.manifestFileURL),
            backupData: try? Data(contentsOf: storage.manifestBackupFileURL),
            decode: decodedAndValidatedEntries(from:)
        )
        // Private downloads are kept in memory only. Records an older build
        // wrote are dropped at launch, and their partial files removed.
        let privateEntries = recovery.entries.filter { $0.isPrivate == true }
        for entry in privateEntries where entry.isUnfinished {
            if let fileURL = DownloadFileSafety.containedFileURL(
                forRelativePath: entry.relativePath,
                in: storage.downloadsDirectoryURL
            ) {
                try? fileManager.removeItem(at: fileURL)
            }
        }
        persistedDownloads = recovery.entries
            .filter { $0.isPrivate != true }
            .sorted { $0.addedAt > $1.addedAt }
        if recovery.source != .primary || !privateEntries.isEmpty {
            writeManifestLocked(createBackup: false)
        }
    }
    
    private func savePersistedDownloadsLocked() {
        writeManifestLocked(createBackup: true)
    }
    
    private func writeManifestLocked(createBackup: Bool) {
        guard storageIsAvailable,
              let data = try? JSONEncoder().encode(
                  persistedDownloads
                      .filter { $0.isPrivate != true }
                      .sorted { $0.addedAt > $1.addedAt }
              ) else {
            return
        }
        
        if createBackup,
           let currentData = try? Data(contentsOf: storage.manifestFileURL),
           decodedAndValidatedEntries(from: currentData) != nil {
            try? currentData.write(to: storage.manifestBackupFileURL, options: .atomic)
        }
        try? data.write(to: storage.manifestFileURL, options: .atomic)
    }
    
    /// Drops entries whose path would leave the Downloads directory, so a
    /// damaged manifest cannot make later deletes or resumes touch other files.
    private func decodedAndValidatedEntries(from data: Data) -> [PersistedDownloadEntry]? {
        guard let decoded = try? JSONDecoder().decode([PersistedDownloadEntry].self, from: data) else {
            return nil
        }
        return decoded.filter {
            DownloadFileSafety.containedFileURL(
                forRelativePath: $0.relativePath,
                in: storage.downloadsDirectoryURL
            ) != nil
        }
    }
    
    // MARK: - Files
    
    var availableCapacity: Int64? {
        return try? storage.downloadsDirectoryURL
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage
    }
    
    func fileURL(for entry: PersistedDownloadEntry) -> URL {
        return storage.downloadsDirectoryURL.appendingPathComponent(entry.relativePath, isDirectory: false)
    }
    
    func resolvedFileName(
        suggestedFileName: String?,
        sourceURL: URL,
        mimeType: String?
    ) -> String {
        let initialName = sanitizedFileName(
            suggestedFileName: suggestedFileName,
            sourceURL: sourceURL
        )
        
        guard URL(fileURLWithPath: initialName).pathExtension.isEmpty,
              let mimeType,
              let contentType = UTTypeCreatePreferredIdentifierForTag(
                kUTTagClassMIMEType,
                mimeType as CFString,
                nil
              )?.takeRetainedValue(),
              let preferredExtension = UTTypeCopyPreferredTagWithClass(
                contentType,
                kUTTagClassFilenameExtension
              )?.takeRetainedValue() as String? else {
            return initialName
        }
        
        return DownloadFileSafety.sanitizedFileName(
            "\(initialName).\(preferredExtension)",
            fallback: NSLocalizedString("Download", comment: "")
        )
    }
    
    func makeUniqueDestinationURL(for fileName: String) -> URL {
        stateQueue.sync {
            prepareStorageLocked()
            return DownloadFileSafety.uniqueDestinationURL(
                for: fileName,
                in: storage.downloadsDirectoryURL,
                reservedFileNames: Set(persistedDownloads.filter(\.isUnfinished).map(\.relativePath)),
                fileExists: { self.fileManager.fileExists(atPath: $0.path) }
            )
        }
    }
    
    func importFile(from sourceURL: URL, to destinationURL: URL) -> Bool {
        guard fileManager.fileExists(atPath: sourceURL.path),
              DownloadFileSafety.containedFileURL(
                  forRelativePath: destinationURL.lastPathComponent,
                  in: storage.downloadsDirectoryURL
              ) == destinationURL.standardizedFileURL,
              !fileManager.fileExists(atPath: destinationURL.path) else {
            return false
        }
        
        do {
            do {
                try fileManager.moveItem(at: sourceURL, to: destinationURL)
            } catch {
                try fileManager.copyItem(at: sourceURL, to: destinationURL)
                try? fileManager.removeItem(at: sourceURL)
            }
            return true
        } catch {
            try? fileManager.removeItem(at: destinationURL)
            return false
        }
    }
    
    func resolvedFileSize(at url: URL) -> Int64? {
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber else {
            return nil
        }
        
        return size.int64Value
    }
    
    private func sanitizedFileName(suggestedFileName: String?, sourceURL: URL) -> String {
        let fallbackName = sourceURL.lastPathComponent.isEmpty
        ? NSLocalizedString("Download", comment: "")
        : sourceURL.lastPathComponent
        let candidateName: String
        if let suggestedFileName = suggestedFileName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !suggestedFileName.isEmpty {
            candidateName = suggestedFileName
        } else {
            candidateName = fallbackName
        }
        return DownloadFileSafety.sanitizedFileName(
            candidateName,
            fallback: NSLocalizedString("Download", comment: "")
        )
    }
    
    // MARK: - Notifications
    
    private func postDidChange() {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .downloadStoreDidChange, object: self)
        }
    }
}
