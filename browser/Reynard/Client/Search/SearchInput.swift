import Foundation

/// Shared by the address bar, the engine editor and the suggestion client.
enum SearchInput {
    nonisolated private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    nonisolated static func encodedTerm(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    static func normalizedTemplate(_ input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains("%s"), !trimmed.hasPrefix("//") else { return nil }
        let template = trimmed.contains("://") ? trimmed : "https://" + trimmed
        // Placeholders are data. Never let a search change the destination host.
        let example = template.replacingOccurrences(of: "%s", with: "reynard")
        guard let url = URL(string: example), URLUtils.isWebURL(url),
              url.user == nil, url.password == nil,
              let schemeEnd = template.range(of: "://")?.upperBound,
              let boundary = template[schemeEnd...].firstIndex(where: { "/?#".contains($0) }),
              !template[..<boundary].contains("%s") else { return nil }
        return template
    }

    /// Local matching remains available when a string looks like an address.
    static func allowsNetworkSuggestions(for query: String) -> Bool {
        let value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.count <= 256, value.utf8.count <= 1024,
              value.rangeOfCharacter(from: .controlCharacters) == nil,
              !value.contains("://"), !value.contains("@") else { return false }
        if value.contains(where: \.isWhitespace) { return true }
        return value.lowercased() != "localhost"
            && !value.contains(where: { "./:?#=&\\".contains($0) })
    }

    static func distinctSuggestions(_ values: [String], excluding query: String) -> [String] {
        var seen = Set([query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()])
        return values.compactMap {
            let text = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            return !text.isEmpty && seen.insert(text.lowercased()).inserted ? text : nil
        }
    }

    // URL paths, queries and fragments can be case-sensitive. Preserve all of them.
    nonisolated static func identity(for url: URL) -> String {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = parts.host, let scheme = parts.scheme else { return url.absoluteString }
        parts.scheme = scheme.lowercased()
        parts.host = host.lowercased()
        if parts.percentEncodedPath.isEmpty { parts.percentEncodedPath = "/" }
        return parts.string ?? url.absoluteString
    }
}
