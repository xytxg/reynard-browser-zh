//
//  BrowserWindowManager.swift
//  Reynard
//
//  Created by Minh Ton on 24/11/26.
//

import UIKit

final class BrowserWindowManager {
    static let shared = BrowserWindowManager()
    
    private let tabStore = TabManagementStore.shared
    private var windows: [BrowserWindow] = []
    
    var browsers: [BrowserViewController] {
        return windows.map(\.browser)
    }
    
    private init() {
        if !UIApplication.shared.supportsMultipleScenes {
            tabStore.mergeAllWindows()
        }
        removeDiscardedWindows()
        
        NotificationCenter.default.addObserver(
            forName: .sceneSessionsDidDiscard,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.removeDiscardedWindows()
        }
        
        NotificationCenter.default.addObserver(
            forName: .criticalMemoryPressureDidReceive,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.browsers.forEach { $0.tabManager.suspendInactiveTabs() }
        }
    }
    
    // MARK: - Window Lifecycle
    
    func connect(_ windowScene: UIWindowScene, draggedTabID: UUID?) -> BrowserWindow {
        let sceneID = windowScene.session.persistentIdentifier
        let startup: TabStartup
        if let draggedTabID,
           let transfer = detachTab(withID: draggedTabID, from: browsers) {
            startup = TabStartup(windowID: tabStore.createWindow(sceneID: sceneID), transfer: transfer)
        } else {
            startup = TabStartup(windowID: tabStore.windowID(forSceneID: sceneID), transfer: nil)
        }
        
        let window = BrowserWindow(windowScene: windowScene, startup: startup)
        windows.append(window)
        return window
    }
    
    func activate(_ window: BrowserWindow) {
        guard let index = windows.firstIndex(where: { $0 === window }) else {
            return
        }
        windows.insert(windows.remove(at: index), at: 0)
    }
    
    func disconnect(_ window: BrowserWindow) {
        windows.removeAll { $0 === window }
        tabStore.flushPendingWrites()
        window.browser.tabManager.discardAllTabs()
    }
    
    private func removeDiscardedWindows() {
        tabStore.removeWindows(
            notMatchingSceneIDs: Set(UIApplication.shared.openSessions.map(\.persistentIdentifier)),
            supportsMultipleScenes: UIApplication.shared.supportsMultipleScenes
        )
    }
    
    // MARK: - Tabs
    
    func removeAllTabs() {
        let clearedTabIDs = browsers.flatMap { $0.tabManager.regularTabs.map(\.id) }
        for browser in browsers {
            browser.tabManager.removeAllTabs(mode: .regular)
            browser.tabManager.removeAllTabs(mode: .private)
        }
        // [reynard-browser-zh] removeAllTabs records regular tabs as recently
        // closed. Clearing open tabs must not leave them restorable, so drop
        // only those records (tabs closed earlier stay in Recently Closed) and
        // the stored session before the replacement tabs are created. These
        // calls are ordered on the store's serial queue after the writes
        // queued above.
        clearedTabIDs.forEach { tabStore.removeRecentlyClosedTab(id: $0) }
        tabStore.clearPersistedSession()
        for browser in browsers {
            browser.tabManager.createTab(selecting: true, mode: .regular)
        }
        
        tabStore.removeWindows(
            notMatchingSceneIDs: Set(UIApplication.shared.connectedScenes.map(\.session.persistentIdentifier)),
            supportsMultipleScenes: UIApplication.shared.supportsMultipleScenes
        )
    }
    
    func moveTab(withID tabID: UUID, to browser: BrowserViewController, at index: Int) {
        guard let transfer = detachTab(withID: tabID, from: browsers.filter { $0 !== browser }) else {
            return
        }
        
        browser.tabManager.adopt(transfer, at: index)
    }
    
    private func detachTab(withID tabID: UUID, from browsers: [BrowserViewController]) -> TabTransfer? {
        for browser in browsers {
            if let transfer = browser.tabManager.detachTab(withID: tabID) {
                return transfer
            }
        }
        return nil
    }
}
