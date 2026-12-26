//
//  HomepageFaviconLoader.swift
//  Reynard
//
//  Created by Minh Ton on 24/6/26.
//

import UIKit

final class HomepageFaviconLoader {
    private static let faviconStore = FaviconStore.shared
    private static let fallbackIconName = "reynard.globe"
    
    private let updateIcon: (UIImage?, UIColor?, Bool) -> Void
    private var representedURL: URL?
    private var generation = 0
    
    init(_ updateIcon: @escaping (UIImage?, UIColor?, Bool) -> Void) {
        self.updateIcon = updateIcon
    }
    
    func loadIcon(for url: URL) {
        guard representedURL != url else { return }
        generation &+= 1
        let request = generation
        representedURL = url

        if let bundledImage = UIImage(named: Self.bundledIconName(for: url)) {
            updateIcon(bundledImage, nil, false)
            return
        }
        
        applyFallbackIcon()
        Self.faviconStore.readCachedPresentation(for: url) { [weak self] presentation in
            guard let self, self.generation == request, self.representedURL == url else { return }
            guard let presentation else { self.representedURL = nil; return }
            self.updateIcon(presentation.image, nil, presentation.shouldInset)
        }
    }

    func reset() {
        generation &+= 1
        representedURL = nil
        applyFallbackIcon()
    }

    private func applyFallbackIcon() {
        updateIcon(UIImage(named: Self.fallbackIconName), .secondaryLabel, false)
    }
    
    private static func bundledIconName(for url: URL) -> String {
        var iconName = url.absoluteString
        
        if let schemeRange = iconName.range(of: "://") {
            iconName.removeSubrange(iconName.startIndex..<schemeRange.upperBound)
        }
        
        if iconName.hasPrefix("www.") {
            iconName.removeFirst(4)
        }
        
        while iconName.hasSuffix("/") {
            iconName.removeLast()
        }
        
        return iconName
    }
}
