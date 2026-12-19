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
        publish(.empty)
    }

    func updateQuery(_ query: String, openTabs: [UserDataSearch.OpenTab], isPrivate: Bool) {
        cancelPending()
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else {
            publish(.empty)
            return
        }

        let generation = requestID
        updateSearchCompletionProviderIfNeeded()
        // Never publish the previous query's best match or completions under a new key.
        var fresh = SearchResults.empty
        fresh.query = query
        fresh.topDomainCompletions = topDomainCompletion.completions(for: term, limit: 4)
        fresh.usesProvider = Prefs.SearchSettings.networkSuggestions
            && SearchInput.allowsNetworkSuggestions(for: query)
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

        guard fresh.usesProvider else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, generation == self.requestID,
                  Prefs.SearchSettings.showSearchSuggestions,
                  Prefs.SearchSettings.networkSuggestions,
                  !isPrivate || Prefs.SearchSettings.showSearchSuggestionsInPrivateBrowsing else { return }
            self.completionTask = self.searchCompletion.fetchCompletions(for: term) { [weak self] values in
                DispatchQueue.main.async { [weak self] in
                    guard let self, generation == self.requestID else { return }
                    var next = self.results
                    next.completions = SearchInput.distinctSuggestions(values, excluding: term)
                    self.publish(next)
                }
            }
        }
        networkWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(280), execute: work)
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
        
        searchCompletion = SearchCompletion(provider: provider)
    }
}
