//
//  SiteMetadataStore.swift
//  Reynard
//
//  Created by Minh Ton on 24/6/26.
//

import CryptoKit
import Foundation
import UIKit

struct SiteMetadataSnapshot {
    let url: URL
    let finalURL: URL
    let metadata: [String: String]
    let ogImageKey: String?
    let ogImage: UIImage?
}

struct SiteMetadataRecord: Codable {
    let url: String
    let finalURL: String
    let metadata: [String: String]
    let ogImageKey: String?
    let updatedAt: Date
}

final class SiteMetadataStore {
    static let shared = SiteMetadataStore()
    
    private static let directoryName = "SiteMetadata"
    private static let indexFileName = "SiteMetadataStore"
    private static let imageFilePrefix = "img-"
    private static let maxHTMLBytes = 768 * 1024
    private static let maxImageBytes = 4 * 1024 * 1024
    private static let maxImagePixelSize = 512
    private static let maxRedirectDepth = 3
    
    private struct StorageURLs {
        let directoryURL: URL
        let indexURL: URL
    }
    
    private struct HTMLDocument {
        let html: String
        let url: URL
    }
    
    private struct RemoteImage {
        let image: UIImage
        let data: Data
        let url: URL
    }
    
    private let fileManager: FileManager
    private let storage: StorageURLs
    private let stateQueue = DispatchQueue(label: "com.minh-ton.Reynard.SiteMetadataStore.Queue", qos: .utility)
    private var records: [String: SiteMetadataRecord] = [:]
    private struct Request {
        let id: UUID
        let task: Task<SiteMetadataSnapshot?, Never>
    }
    private var activeRequests: [String: Request] = [:]
    
    private static let metaTagExpression = try? NSRegularExpression(
        pattern: "(?is)<meta\\b[^>]*>",
        options: []
    )
    private static let attributeExpression = try? NSRegularExpression(
        pattern: "(?is)([A-Za-z_:][-A-Za-z0-9_:.]*)\\s*=\\s*(\"([^\"]*)\"|'([^']*)'|([^\\s>]+))",
        options: []
    )
    
    // MARK: - Lifecycle
    
    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        
        let applicationSupportDirectoryURL = fileManager.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? fileManager.temporaryDirectory
            .appendingPathComponent("ReynardRecovery", isDirectory: true)
        
        let directoryURL = applicationSupportDirectoryURL
            .appendingPathComponent("AppData", isDirectory: true)
            .appendingPathComponent(Self.directoryName, isDirectory: true)
        
        self.storage = StorageURLs(
            directoryURL: directoryURL,
            indexURL: directoryURL.appendingPathComponent(Self.indexFileName, isDirectory: false)
        )
        
        stateQueue.async { [self] in
            prepareStorageLocked()
            loadRecordsLocked()
        }
    }
    
    // MARK: - Metadata
    
    func metadata(for url: URL, allowNetwork: Bool) async -> SiteMetadataSnapshot? {
        guard let sanitizedURL = URLUtils.sanitizedURL(for: url) else { return nil }
        let key = sanitizedURL.absoluteString
        // Read and downsample the preview on the store queue. A private page can
        // use an existing preview but never joins or starts a network request.
        let cached: SiteMetadataSnapshot? = await withCheckedContinuation { continuation in
            stateQueue.async {
                continuation.resume(returning: self.snapshotLocked(for: sanitizedURL))
            }
        }
        guard cached == nil, allowNetwork, !Task.isCancelled else { return cached }

        let task = stateQueue.sync { () -> Task<SiteMetadataSnapshot?, Never> in
            if let active = activeRequests[key] { return active.task }

            let id = UUID()
            let task = Task<SiteMetadataSnapshot?, Never>(priority: .utility) { [weak self] in
                guard let self else { return nil }
                let snapshot = await self.fetchAndStoreMetadata(for: sanitizedURL)
                self.stateQueue.async {
                    if self.activeRequests[key]?.id == id { self.activeRequests[key] = nil }
                }
                return snapshot
            }
            activeRequests[key] = Request(id: id, task: task)
            return task
        }
        return await task.value
    }

    func prune(keeping urls: [URL]) {
        let retainedKeys = Set(urls.compactMap { URLUtils.sanitizedURL(for: $0)?.absoluteString })
        stateQueue.async {
            for key in self.activeRequests.keys.filter({ !retainedKeys.contains($0) }) {
                self.activeRequests.removeValue(forKey: key)?.task.cancel()
            }
            let removedRecords = self.records.filter { key, _ in
                !retainedKeys.contains(key)
            }
            
            guard !removedRecords.isEmpty else {
                return
            }
            
            for key in removedRecords.keys {
                self.records[key] = nil
            }
            
            self.removeUnreferencedImagesLocked(removedImageKeys: removedRecords.values.compactMap(\.ogImageKey))
            self.saveRecordsLocked()
        }
    }
    
    // MARK: - Storage
    
    private func prepareStorageLocked() {
        try? fileManager.createDirectory(at: storage.directoryURL, withIntermediateDirectories: true)
    }
    
    private func loadRecordsLocked() {
        guard let data = try? Data(contentsOf: storage.indexURL) else {
            records = [:]
            return
        }
        
        records = (try? JSONDecoder().decode([String: SiteMetadataRecord].self, from: data)) ?? [:]
    }
    
    private func saveRecordsLocked() {
        guard let data = try? JSONEncoder().encode(records) else {
            return
        }
        
        try? data.write(to: storage.indexURL, options: .atomic)
    }
    
    private func snapshotLocked(for sanitizedURL: URL) -> SiteMetadataSnapshot? {
        guard let record = records[sanitizedURL.absoluteString],
              let url = URL(string: record.url),
              let finalURL = URL(string: record.finalURL) else {
            return nil
        }
        
        return SiteMetadataSnapshot(
            url: url,
            finalURL: finalURL,
            metadata: record.metadata,
            ogImageKey: record.ogImageKey,
            ogImage: record.ogImageKey.flatMap(loadImageLocked)
        )
    }
    
    private func storeLocked(sanitizedURL: URL, finalURL: URL, metadata: [String: String], remoteImage: RemoteImage?) -> SiteMetadataSnapshot {
        let imageKey: String?
        if let remoteImage {
            let key = Self.sha256(remoteImage.data)
            let imageURL = imageFileURL(for: key)
            if !fileManager.fileExists(atPath: imageURL.path) {
                try? remoteImage.data.write(to: imageURL, options: .atomic)
            }
            imageKey = key
        } else {
            imageKey = nil
        }
        
        let record = SiteMetadataRecord(
            url: sanitizedURL.absoluteString,
            finalURL: finalURL.absoluteString,
            metadata: metadata,
            ogImageKey: imageKey,
            updatedAt: Date()
        )
        records[sanitizedURL.absoluteString] = record
        saveRecordsLocked()
        
        return SiteMetadataSnapshot(
            url: sanitizedURL,
            finalURL: finalURL,
            metadata: metadata,
            ogImageKey: imageKey,
            ogImage: remoteImage?.image
        )
    }
    
    private func loadImageLocked(for imageKey: String) -> UIImage? {
        let imageURL = imageFileURL(for: imageKey)
        guard let values = try? imageURL.resourceValues(
            forKeys: [.isRegularFileKey, .fileSizeKey]
        ),
        values.isRegularFile == true,
        let fileSize = values.fileSize,
        fileSize > 0,
        fileSize <= Self.maxImageBytes,
        let data = try? Data(contentsOf: imageURL, options: [.mappedIfSafe]),
        let prepared = ImageUtils.prepareJPEGImage(
            from: data,
            maximumPixelSize: Self.maxImagePixelSize
        ),
        let image = UIImage(data: prepared.data) else {
            return nil
        }
        
        return image
    }
    
    private func removeUnreferencedImagesLocked(removedImageKeys: [String]) {
        let retainedImageKeys = Set(records.values.compactMap(\.ogImageKey))
        for imageKey in removedImageKeys where !retainedImageKeys.contains(imageKey) {
            let imageURL = imageFileURL(for: imageKey)
            if fileManager.fileExists(atPath: imageURL.path) {
                try? fileManager.removeItem(at: imageURL)
            }
        }
    }
    
    private func imageFileURL(for imageKey: String) -> URL {
        storage.directoryURL.appendingPathComponent(Self.imageFilePrefix + imageKey, isDirectory: false)
    }
    
    // MARK: - Fetching
    
    private func fetchAndStoreMetadata(for sanitizedURL: URL) async -> SiteMetadataSnapshot? {
        guard !Task.isCancelled,
              let document = await fetchHTMLDocument(for: sanitizedURL, redirectDepth: 0),
              !Task.isCancelled else {
            return nil
        }
        
        let metadata = openGraphMetadata(in: document.html)
        let remoteImage: RemoteImage?
        if let imageValue = metadata["og:image"],
           let imageURL = URL(string: decodeHTMLEntities(in: imageValue), relativeTo: document.url)?.absoluteURL {
            remoteImage = await fetchRemoteImage(from: imageURL)
        } else {
            remoteImage = nil
        }
        
        return stateQueue.sync {
            guard !Task.isCancelled else { return nil }
            return storeLocked(
                sanitizedURL: sanitizedURL,
                finalURL: document.url,
                metadata: metadata,
                remoteImage: remoteImage
            )
        }
    }
    
    private func fetchHTMLDocument(for url: URL, redirectDepth: Int) async -> HTMLDocument? {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        
        guard let (data, response) = await data(
            for: request,
            maximumByteCount: Self.maxHTMLBytes
        ),
              data.count <= Self.maxHTMLBytes else {
            return nil
        }
        
        let mimeType = (response.mimeType ?? "").lowercased()
        guard mimeType.isEmpty || mimeType.contains("html") || mimeType.contains("xml") else {
            return nil
        }
        
        let html = string(from: data, response: response)
        guard !html.isEmpty else {
            return nil
        }
        
        let finalURL = response.url ?? url
        if redirectDepth < Self.maxRedirectDepth,
           let redirectURL = metaRefreshRedirectURL(in: html, baseURL: finalURL),
           redirectURL != finalURL {
            return await fetchHTMLDocument(for: redirectURL, redirectDepth: redirectDepth + 1)
        }
        
        return HTMLDocument(html: html, url: finalURL)
    }
    
    private func fetchRemoteImage(from url: URL) async -> RemoteImage? {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
        
        guard let (data, response) = await data(
            for: request,
            maximumByteCount: Self.maxImageBytes
        ),
              data.count <= Self.maxImageBytes,
              let prepared = ImageUtils.prepareJPEGImage(
                from: data,
                maximumPixelSize: Self.maxImagePixelSize
              ),
              let image = UIImage(data: prepared.data) else {
            return nil
        }
        
        return RemoteImage(image: image, data: prepared.data, url: response.url ?? url)
    }
    
    private func data(
        for request: URLRequest,
        maximumByteCount: Int
    ) async -> (Data, URLResponse)? {
        guard let requestedURL = request.url,
              URLUtils.isWebURL(requestedURL) else {
            return nil
        }

        return await withCheckedContinuation { continuation in
            let loader = BoundedURLDataLoader(
                maximumByteCount: maximumByteCount,
                timeoutIntervalForRequest: 8,
                timeoutIntervalForResource: 15,
                responseValidator: { response in
                    guard (200...299).contains(response.statusCode),
                          let finalURL = response.url else {
                        return false
                    }
                    return URLUtils.isWebURL(finalURL)
                },
                completion: { result in
                    guard let loadedResponse = try? result.get() else {
                        continuation.resume(returning: nil)
                        return
                    }
                    continuation.resume(
                        returning: (loadedResponse.data, loadedResponse.response)
                    )
                }
            )
            loader.start(with: request)
        }
    }
    
    // MARK: - HTML Parsing
    
    private func openGraphMetadata(in html: String) -> [String: String] {
        guard let metaTagExpression = Self.metaTagExpression else {
            return [:]
        }
        let nsHTML = html as NSString
        let matches = metaTagExpression.matches(in: html, range: NSRange(location: 0, length: nsHTML.length))
        var result: [String: String] = [:]
        
        for match in matches {
            let tag = nsHTML.substring(with: match.range)
            let attributes = attributes(in: tag)
            let property = attributes["property"] ?? attributes["name"] ?? ""
            let content = attributes["content"] ?? ""
            
            guard property.lowercased().hasPrefix("og:"),
                  !content.isEmpty else {
                continue
            }
            
            result[property.lowercased()] = decodeHTMLEntities(in: content)
        }
        
        return result
    }
    
    private func attributes(in tag: String) -> [String: String] {
        guard let attributeExpression = Self.attributeExpression else {
            return [:]
        }
        let nsTag = tag as NSString
        let matches = attributeExpression.matches(in: tag, range: NSRange(location: 0, length: nsTag.length))
        var result: [String: String] = [:]
        
        for match in matches {
            guard match.numberOfRanges >= 6 else {
                continue
            }
            
            let name = nsTag.substring(with: match.range(at: 1)).lowercased()
            let value: String
            if match.range(at: 3).location != NSNotFound {
                value = nsTag.substring(with: match.range(at: 3))
            } else if match.range(at: 4).location != NSNotFound {
                value = nsTag.substring(with: match.range(at: 4))
            } else if match.range(at: 5).location != NSNotFound {
                value = nsTag.substring(with: match.range(at: 5))
            } else {
                value = ""
            }
            
            result[name] = value
        }
        
        return result
    }
    
    private func metaRefreshRedirectURL(in html: String, baseURL: URL) -> URL? {
        guard let metaTagExpression = Self.metaTagExpression else {
            return nil
        }
        let nsHTML = html as NSString
        let matches = metaTagExpression.matches(in: html, range: NSRange(location: 0, length: nsHTML.length))
        
        for match in matches {
            let tag = nsHTML.substring(with: match.range)
            let attributes = attributes(in: tag)
            let httpEquiv = attributes["http-equiv"]?.lowercased() ?? ""
            guard httpEquiv == "refresh",
                  let content = attributes["content"] else {
                continue
            }
            
            let parts = content.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2 else {
                continue
            }
            
            let redirectPart = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard redirectPart.lowercased().hasPrefix("url=") else {
                continue
            }
            
            let value = redirectPart.dropFirst(4).trimmingCharacters(in: .whitespacesAndNewlines)
            let unquotedValue = value.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            if let redirectURL = URL(string: decodeHTMLEntities(in: unquotedValue), relativeTo: baseURL)?.absoluteURL {
                return redirectURL
            }
        }
        
        return nil
    }
    
    private func string(from data: Data, response: URLResponse) -> String {
        if let encodingName = response.textEncodingName,
           let encoding = String.Encoding.ianaCharacterSetName(encodingName),
           let string = String(data: data, encoding: encoding) {
            return string
        }
        
        if let string = String(data: data, encoding: .utf8) {
            return string
        }
        
        if let string = String(data: data, encoding: .isoLatin1) {
            return string
        }
        
        return ""
    }
    
    private func decodeHTMLEntities(in string: String) -> String {
        string
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
    }
    
    private static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
