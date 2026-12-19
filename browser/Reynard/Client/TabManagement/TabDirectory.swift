import Foundation

/// Immutable snapshot of one window and one mode. Does not retain a Gecko session.
struct TabDirectory {
    struct Entry {
        let id: UUID
        let title: String
        let address: String?
        let isPlaying: Bool
        let selectionOrder: Int

        var host: String? {
            URLUtils.webURL(from: address)?.host
        }

        var displayTitle: String {
            let text = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { return text }
            return host ?? NSLocalizedString("Homepage", comment: "")
        }
    }

    enum Scope: Int {
        case all, duplicates, playing
    }

    private struct Indexed {
        let entry: Entry
        let key: String?
        let searchable: String
    }
    private let ordered: [Indexed]
    private let duplicates: Set<String>

    init(_ entries: [Entry]) {
        var seen = Set<String>()
        var repeated = Set<String>()
        let indexed = entries.map { entry -> Indexed in
            let url = URLUtils.webURL(from: entry.address)
            let key = url.map(SearchInput.identity)
            if let key, !seen.insert(key).inserted { repeated.insert(key) }
            // Avoid putting credentials, a query string or fragments in the UI index.
            let text = [entry.displayTitle, url?.host ?? "", url?.path ?? ""].joined(separator: " ")
            return Indexed(entry: entry, key: key, searchable: Self.fold(text))
        }
        ordered = indexed.sorted { $0.entry.selectionOrder > $1.entry.selectionOrder }
        duplicates = repeated
    }

    func results(for query: String, in scope: Scope) -> [Entry] {
        let tokens = Self.fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
        return ordered.compactMap { item in
            switch scope {
            case .duplicates:
                guard let key = item.key, duplicates.contains(key) else { return nil }
            case .playing:
                guard item.entry.isPlaying else { return nil }
            case .all:
                break
            }
            guard tokens.allSatisfy({ item.searchable.contains($0) }) else { return nil }
            return item.entry
        }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }
}
