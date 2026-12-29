import Foundation

// Test adapters for the SQLite stores and the remote provider. No real history,
// preferences, network connections or Gecko sessions are used in this executable.
enum Prefs {
    enum SearchSettings {
        static var searchEngine: SearchEngine = .google
        static var customSearchTemplate = ""
        static var networkSuggestions = true
        static var showSearchSuggestions = true
        static var showSearchSuggestionsInPrivateBrowsing = false
        static var searchSuggestionProvider = SearchCompletion.Provider.google
        static var searchOpenedTabs = true
        static var searchBookmarks = true
        static var searchBrowsingHistory = true
    }
}

struct BookmarkSnapshot {
    let title: String
    let url: URL
}

struct HistorySiteSnapshot {
    let title: String
    let url: URL
    let lastVisitedAt: Date
}

final class BookmarkStore {
    static let shared = BookmarkStore()
    var reads = 0
    func bookmarks(matchingPrefix query: String, limit: Int) -> [BookmarkSnapshot] {
        reads += 1
        return []
    }
    func bookmarks(matching query: String, limit: Int) -> [BookmarkSnapshot] {
        reads += 1
        return []
    }
}

final class HistoryStore {
    static let shared = HistoryStore()
    struct Snapshot { let items: [HistorySiteSnapshot] }
    var reads = 0
    func search(matching query: String, limit: Int) -> Snapshot {
        reads += 1
        let item = HistorySiteSnapshot(title: query, url: URL(string: "https://example.org/a")!, lastVisitedAt: Date())
        return Snapshot(items: [item])
    }
}

final class BoundedURLDataLoader {
    var cancelled = false
    func cancel() { cancelled = true }
}

final class SearchCompletion {
    enum Provider { case google }
    let provider: Provider
    init(provider: Provider) { self.provider = provider }
    var requests: [String] = []
    var callbacks: [([String]) -> Void] = []
    var tasks: [BoundedURLDataLoader] = []
    func fetchCompletions(for term: String, completion: @escaping ([String]) -> Void) -> BoundedURLDataLoader? {
        let task = BoundedURLDataLoader()
        tasks.append(task)
        callbacks.append(completion)
        requests.append(term)
        return task
    }
}

struct DownloadItemSnapshot {
    enum State { case downloading, paused, completed, failed, cancelled }
    let state: State
    let fileExists: Bool
    let fileName = "Demo.PDF"
    let sourceURL = URL(string: "https://docs.example.org/file?code=sensitive")!
}

@main
struct BrowserInteractionTests {
    static func main() {
        testEngine()
        testRanking()
        testDirectory()
        testSettingsAndDownloads()
        testSearchLifecycle()
        print("BrowserInteractionTests: all tests passed")
    }

    static func testEngine() {
        let query = "C++ & 中文=100% #1/?"
        for engine in SearchEngine.allCases where engine != .custom {
            Prefs.SearchSettings.searchEngine = engine
            let raw = SearchEngine.destination(for: query)
            let url = URLComponents(string: raw)!
            precondition(url.scheme == "https" && url.queryItems?.count == 1)
            precondition(url.queryItems?.first?.value == query && !raw.contains("+"))
        }
        for value in ["ftp://evil.test/?q=%s", "https://%s.test/", "https://user:h@test.com/%s", "example.com", "//test/%s"] {
            precondition(!SearchEngine.canSearch(using: value), value)
        }
        Prefs.SearchSettings.searchEngine = .custom
        Prefs.SearchSettings.customSearchTemplate = " example.com/search?q=%s&lang=zh "
        precondition(SearchEngine.destination(for: "a&b") == "https://example.com/search?q=a%26b&lang=zh")
        Prefs.SearchSettings.customSearchTemplate = "bad"
        precondition(SearchEngine.destination(for: "ok") == "https://www.google.com/search?q=ok")
        for value in ["  ", "https://example.com/private?q=1", "me@test.example", "localhost:9080",
                      "about:config", "file/name", "a\nb", String(repeating: "a", count: 257)] {
            precondition(!SearchInput.allowsNetworkSuggestions(for: value), value)
        }
        precondition(SearchInput.allowsNetworkSuggestions(for: "Swift 中文教程"))
        precondition(SearchInput.distinctSuggestions([" a ", "", "B", "b", "中文"], excluding: "A") == ["B", "中文"])
        print("PASS engine encoding, custom templates and suggestion limits")
    }

    static func testRanking() {
        func hit(_ type: UserDataSearchResult.Source, _ address: String) -> UserDataSearchResult {
            UserDataSearchResult(source: type, title: "Browser", url: URL(string: address)!,
                                 tabID: type == .tab ? UUID() : nil, lastVisitedAt: nil)
        }
        let history = hit(.history, "https://EXAMPLE.org/Read")
        let tab = hit(.tab, "https://example.org/Read")
        let bookmark = hit(.bookmark, "https://example.org/read")
        let rows = [history, tab, bookmark]
        let match = SearchRanking.results(query: "bro", primary: rows, matches: rows, limit: 5)
        precondition(match.bestMatch == tab && match.results == [bookmark])
        precondition(SearchRanking.rankedMatches(from: rows, query: "x", limit: 0).isEmpty)
        let local = UserDataSearch()
        let regular = local.search(query: "query", openTabs: [], sources: .init(isPrivate: false))
        precondition(regular.bestMatch?.source == .history && regular.results.isEmpty)
        precondition(HistoryStore.shared.reads == 1 && BookmarkStore.shared.reads == 2)
        let id = UUID()
        let result = local.search(query: "fox", openTabs: [.init(id: id, title: "Fox", url: "https://example.org/")],
                                  sources: .init(isPrivate: true))
        precondition(result.bestMatch?.tabID == id)
        precondition(HistoryStore.shared.reads == 1 && BookmarkStore.shared.reads == 2)
        print("PASS best match, case-sensitive paths, single history query and private sources")
    }

    static func testDirectory() {
        func entry(_ title: String, _ url: String?, _ order: Int) -> TabDirectory.Entry {
            .init(id: UUID(), title: title, address: url, isPlaying: order == 1, selectionOrder: order)
        }
        let rows = [
            entry("Safari", "https://example.org/docs", 1),
            entry("中文 Résumé", "https://EXAMPLE.org/docs", 2),
            entry("", "https://example.org/Docs", 3),
            entry("Other", "https://example.org/docs?token=hidden", 4),
            entry("", nil, 0), entry("", "about:blank", 0)
        ]
        let index = TabDirectory(rows)
        precondition(index.results(for: "", in: .duplicates).map(\.id) == [rows[1].id, rows[0].id])
        precondition(index.results(for: "RESUME 中文 example", in: .all).first?.id == rows[1].id)
        precondition(index.results(for: "docs", in: .playing).map(\.id) == [rows[0].id])
        precondition(index.results(for: "hidden", in: .all).isEmpty)
        precondition(index.results(for: "example", in: .all).first?.id == rows[3].id)
        print("PASS tab scopes, order, Chinese and diacritic-insensitive matching")
    }

    static func testSettingsAndDownloads() {
        precondition(SettingsQuery(" 隐私  DoH ").matches("隐私 加密 DNS doh"))
        precondition(!SettingsQuery("壁纸 UA").matches("首页 壁纸"))
        precondition(SettingsQuery("").matches("JIT"))
        for (state, exists, expected): (DownloadItemSnapshot.State, Bool, DownloadFilter) in [
            (.downloading, false, .active), (.paused, true, .active), (.cancelled, false, .issues),
            (.failed, false, .issues), (.completed, false, .issues), (.completed, true, .complete)
        ] {
            let item = DownloadItemSnapshot(state: state, fileExists: exists)
            precondition(DownloadFilter.allCases.filter { $0.includes(item, matching: "pdf") } == [.all, expected])
            precondition(expected.includes(item, matching: "DOCS"))
            precondition(!expected.includes(item, matching: "sensitive"))
        }
        print("PASS settings search, download status and origin search")
    }

    static func testSearchLifecycle() {
        let client = SearchCompletion(provider: .google)
        let model = SearchViewModel(searchCompletion: client)
        var snapshot = SearchResults.empty
        model.resultsDidChange = { snapshot = $0 }
        func waitFor(_ predicate: () -> Bool) {
            let deadline = Date().addingTimeInterval(3)
            while !predicate() && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            }
            precondition(predicate(), "Search callback timeout")
        }
        let reads = HistoryStore.shared.reads
        for word in ["r", "re", "rey", "reynard"] {
            model.updateQuery(word, openTabs: [], isPrivate: false)
        }
        waitFor { client.requests.count == 1 && snapshot.bestMatch != nil }
        precondition(client.requests == ["reynard"] && HistoryStore.shared.reads == reads + 1)
        model.updateQuery("another", openTabs: [], isPrivate: false)
        precondition(snapshot.query == "another" && snapshot.bestMatch == nil && snapshot.completions.isEmpty)
        precondition(client.tasks[0].cancelled)
        client.callbacks[0](["stale"])
        waitFor { client.requests.count == 2 }
        precondition(snapshot.completions.isEmpty)
        client.callbacks[1](["another", "NEW", "new"])
        waitFor { snapshot.completions == ["NEW"] }
        model.updateQuery("another word", openTabs: [], isPrivate: false)
        precondition(snapshot.completions.isEmpty)
        let previousReads = HistoryStore.shared.reads
        model.updateQuery("another", openTabs: [], isPrivate: false)
        precondition(snapshot.completions == ["NEW"] && snapshot.bestMatch == nil)
        waitFor { snapshot.bestMatch != nil }
        RunLoop.main.run(until: Date().addingTimeInterval(0.35))
        precondition(client.requests.count == 2 && HistoryStore.shared.reads == previousReads + 1)
        model.updateQuery("another", openTabs: [], isPrivate: true)
        precondition(snapshot.completions.isEmpty && !snapshot.usesProvider)
        model.updateQuery("another", openTabs: [], isPrivate: false)
        precondition(snapshot.completions.isEmpty)
        model.clear()
        print("PASS editing reuses remote results, refreshes local matches and isolates private queries")
        model.updateQuery("discard", openTabs: [], isPrivate: false)
        model.clear()
        RunLoop.main.run(until: Date().addingTimeInterval(0.35))
        precondition(snapshot == .empty && client.requests.count == 2)
        Prefs.SearchSettings.networkSuggestions = false
        model.updateQuery("offline", openTabs: [], isPrivate: false)
        waitFor { snapshot.bestMatch?.title == "offline" }
        precondition(!snapshot.usesProvider)
        Prefs.SearchSettings.networkSuggestions = true
        model.updateQuery("private", openTabs: [], isPrivate: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.35))
        precondition(client.requests.count == 2 && snapshot.bestMatch == nil)
        model.updateQuery("   ", openTabs: [], isPrivate: false)
        precondition(snapshot == .empty)
        print("PASS debounce, cancellation, late replies, private and offline searches")
    }
}
