//
//  IncomingBrowserURL.swift
//  Reynard
//
//  Created by OpenAI Codex on 29/8/26.
//

import Foundation

enum IncomingBrowserURL {
    nonisolated static func resolve(_ incomingURL: URL) -> URL? {
        if URLUtils.isWebURL(incomingURL) {
            return incomingURL
        }

        guard incomingURL.scheme?.lowercased() == "reynard",
              let components = URLComponents(url: incomingURL, resolvingAgainstBaseURL: false),
              let wrappedValue = components.queryItems?.first(where: { $0.name == "url" })?.value,
              let wrappedURL = URL(string: wrappedValue),
              URLUtils.isWebURL(wrappedURL) else {
            return nil
        }

        return wrappedURL
    }

    // Shared text is a search term only. Never interpret it as a navigation scheme.
    nonisolated static func sharedText(_ url: URL) -> String? {
        guard url.scheme?.lowercased() == "reynard", url.host == "open",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              items.count == 1, items.first?.name == "text",
              let text = items.first?.value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, text.utf8.count <= 4096 else { return nil }
        return text
    }

    nonisolated static func firstResolvedURL(in incomingURLs: [URL]) -> URL? {
        return incomingURLs
            .compactMap(resolve)
            .sorted { $0.absoluteString < $1.absoluteString }
            .first
    }
}
