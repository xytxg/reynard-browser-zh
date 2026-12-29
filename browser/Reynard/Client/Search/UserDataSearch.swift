//
//  UserDataSearch.swift
//  Reynard
//
//  Created by Minh Ton on 11/6/26.
//

import Foundation

final class UserDataSearch {
    struct OpenTab {
        let id: UUID
        let title: String
        let url: String?
    }
    
    private enum Limits {
        static let bestMatchCandidateCount = 10
        static let resultCount = 5
    }
    
    private let bookmarkStore: BookmarkStore
    private let historyStore: HistoryStore
    
    init(
        bookmarkStore: BookmarkStore = .shared,
        historyStore: HistoryStore = .shared
    ) {
        self.bookmarkStore = bookmarkStore
        self.historyStore = historyStore
    }
    
    // MARK: - Search
    
    struct Sources {
        let tabs: Bool
        let history: Bool
        let bookmarks: Bool

        init(isPrivate: Bool) {
            tabs = Prefs.SearchSettings.searchOpenedTabs
            history = !isPrivate && Prefs.SearchSettings.searchBrowsingHistory
            bookmarks = !isPrivate && Prefs.SearchSettings.searchBookmarks
        }
    }

    func search(query: String, openTabs: [OpenTab], sources: Sources) -> UserDataSearchResults {
        let limit = Limits.bestMatchCandidateCount
        let tabs = sources.tabs
            ? matchingOpenTabs(openTabs, query: query, limit: limit).compactMap(tabResult)
            : []
        let history = sources.history
            ? historyStore.search(matching: query, limit: limit).items.map(historyResult)
            : []
        // The prefix index and full-text ranker have different semantics.
        let prefixes = sources.bookmarks
            ? bookmarkStore.bookmarks(matchingPrefix: query, limit: limit).map(bookmarkResult)
            : []
        let bookmarks = sources.bookmarks
            ? bookmarkStore.bookmarks(matching: query, limit: limit).map(bookmarkResult)
            : []
        return SearchRanking.results(
            query: query, primary: tabs + prefixes + history,
            matches: tabs + bookmarks + history, limit: Limits.resultCount
        )
    }

    private func matchingOpenTabs(_ openTabs: [OpenTab], query: String, limit: Int) -> [OpenTab] {
        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedQuery.isEmpty, limit > 0 else {
            return []
        }
        
        let strippedQuery = URLUtils.normalizedURLMatchString(from: normalizedQuery)
        let matches = openTabs.lazy.filter { tab in
            let title = tab.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let urlValue = tab.url?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let strippedURL = URLUtils.normalizedURLMatchString(from: urlValue)
            let titleMatches = !title.isEmpty && title.contains(normalizedQuery)
            let urlMatches = !strippedURL.isEmpty && !strippedQuery.isEmpty && strippedURL.hasPrefix(strippedQuery)
            return titleMatches || urlMatches
        }
        return Array(matches.prefix(limit))
    }
    
    // MARK: - Result Mapping
    
    private func bookmarkResult(from bookmark: BookmarkSnapshot) -> UserDataSearchResult {
        UserDataSearchResult(
            source: .bookmark,
            title: resultTitle(bookmark.title, fallbackURL: bookmark.url),
            url: bookmark.url,
            tabID: nil,
            lastVisitedAt: nil
        )
    }
    
    private func tabResult(from tab: OpenTab) -> UserDataSearchResult? {
        guard let urlString = tab.url, let url = URL(string: urlString) else {
            return nil
        }
        
        return UserDataSearchResult(
            source: .tab,
            title: resultTitle(tab.title, fallbackURL: url),
            url: url,
            tabID: tab.id,
            lastVisitedAt: nil
        )
    }
    
    private func historyResult(from site: HistorySiteSnapshot) -> UserDataSearchResult {
        UserDataSearchResult(
            source: .history,
            title: resultTitle(site.title, fallbackURL: site.url),
            url: site.url,
            tabID: nil,
            lastVisitedAt: site.lastVisitedAt
        )
    }
    
    private func resultTitle(_ title: String, fallbackURL: URL) -> String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedTitle.isEmpty ? fallbackURL.host ?? fallbackURL.absoluteString : trimmedTitle
    }
}
