//
//  SearchViewModel.swift
//  Reynard
//
//  Created by Minh Ton on 11/6/26.
//

import Foundation

struct SearchResults: Equatable {
    var query: String
    var bestMatch: UserDataSearchResult?
    var usesProvider = false
    var topDomainCompletions: [String]
    var completions: [String]
    var userDataResults: [UserDataSearchResult]
    
    static let empty = SearchResults(
        query: "",
        bestMatch: nil,
        topDomainCompletions: [],
        completions: [],
        userDataResults: []
    )
}

final class SearchViewModel {
    var resultsDidChange: ((SearchResults) -> Void)?
    var searchSuggestionProvider: SearchCompletion.Provider {
        return searchCompletion.provider
    }
    
    private let userDataSearch: UserDataSearch
    private let topDomainCompletion: TopDomainCompletion
    private var searchCompletion: SearchCompletion
    private let localQueue = DispatchQueue(label: "Reynard.Search.Local", qos: .userInitiated)
    private var localWork: DispatchWorkItem?
    private var networkWork: DispatchWorkItem?
    private var requestID = 0
    private var completionTask: BoundedURLDataLoader?
    // Only keep successful suggestions for the current address-bar edit.
    // Local results depend on open tabs and live history, so always refresh them.
    private var suggestions = SearchResultCache<[String]>(countLimit: 16)
    private var results = SearchResults.empty
    
    init(
        userDataSearch: UserDataSearch = UserDataSearch(),
        topDomainCompletion: TopDomainCompletion = TopDomainCompletion(),
        searchCompletion: SearchCompletion = SearchCompletion(provider: Prefs.SearchSettings.searchSuggestionProvider)
    ) {
        self.userDataSearch = userDataSearch
        self.topDomainCompletion = topDomainCompletion
        self.searchCompletion = searchCompletion
    }
    
    deinit {
        localWork?.cancel()
        networkWork?.cancel()
        completionTask?.cancel()
    }

    func cancelPending() {
        requestID &+= 1
        localWork?.cancel()
        networkWork?.cancel()
        completionTask?.cancel()
        localWork = nil
        networkWork = nil
        completionTask = nil
    }

    func clear() {
        cancelPending()
        suggestions.removeAll()
        publish(.empty)
    }

    func updateQuery(_ query: String, openTabs: [UserDataSearch.OpenTab], isPrivate: Bool) {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else {
            clear()
            return
        }

        cancelPending()
        let generation = requestID
        updateSearchCompletionProviderIfNeeded()
        // Never publish the previous query's best match or completions under a new key.
        var fresh = SearchResults.empty
        fresh.query = query
        fresh.topDomainCompletions = topDomainCompletion.completions(for: term, limit: 4)
        let providerEnabled = canUseProvider(isPrivate: isPrivate)
        fresh.usesProvider = providerEnabled && SearchInput.allowsNetworkSuggestions(for: query)
        if isPrivate || !providerEnabled {
            suggestions.removeAll()
        } else if fresh.usesProvider, let cached = suggestions.value(for: term) {
            fresh.completions = cached
        }
        publish(fresh)
        guard requestID == generation else { return }

        let sources = UserDataSearch.Sources(isPrivate: isPrivate)
        if sources.tabs || sources.history || sources.bookmarks {
            let work = DispatchWorkItem { [weak self, userDataSearch] in
                let local = userDataSearch.search(query: term, openTabs: openTabs, sources: sources)
                DispatchQueue.main.async { [weak self] in
                    guard let self, generation == self.requestID else { return }
                    var next = self.results
                    next.bestMatch = local.bestMatch
                    next.userDataResults = local.results
                    self.publish(next)
                }
            }
            localWork = work
            localQueue.asyncAfter(deadline: .now() + .milliseconds(55), execute: work)
        }

        guard fresh.usesProvider, fresh.completions.isEmpty else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, generation == self.requestID,
                  self.canUseProvider(isPrivate: isPrivate) else { return }
            self.completionTask = self.searchCompletion.fetchCompletions(for: term) { [weak self] values in
                DispatchQueue.main.async { [weak self] in
                    guard let self, generation == self.requestID,
                          self.canUseProvider(isPrivate: isPrivate) else { return }
                    var next = self.results
                    next.completions = SearchInput.distinctSuggestions(values, excluding: term)
                    if !isPrivate, !next.completions.isEmpty {
                        self.suggestions.insert(next.completions, for: term)
                    }
                    self.publish(next)
                }
            }
        }
        networkWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(280), execute: work)
    }

    private func canUseProvider(isPrivate: Bool) -> Bool {
        Prefs.SearchSettings.showSearchSuggestions
            && Prefs.SearchSettings.networkSuggestions
            && (!isPrivate || Prefs.SearchSettings.showSearchSuggestionsInPrivateBrowsing)
            && searchCompletion.provider == Prefs.SearchSettings.searchSuggestionProvider
    }

    private func publish(_ next: SearchResults) {
        guard next != results else { return }
        results = next
        resultsDidChange?(next)
    }

    private func updateSearchCompletionProviderIfNeeded() {
        let provider = Prefs.SearchSettings.searchSuggestionProvider
        guard searchCompletion.provider != provider else {
            return
        }
        
        suggestions.removeAll()
        searchCompletion = SearchCompletion(provider: provider)
    }
}
