//
//  HomepageRootViewController+FrequentlyVisited.swift
//  Reynard
//
//  Created by Minh Ton on 15/12/26.
//

import UIKit

extension HomepageRootViewController {
    // MARK: - Frequently Visited
    
    func reloadFrequentlyVisitedSites() {
        let sites = historyStore.frequentSites(limit: Prefs.HomepageSettings.frequentlyVisitedSiteCount)
        guard sites != frequentlyVisitedSites else {
            return
        }
        
        if !isPrivateBrowsing { metadataStore.prune(keeping: sites.map(\.url)) }
        frequentlyVisitedSites = sites
        
        let retainedURLs = Set(frequentlyVisitedSites.map(\.url))
        for url in previewTasks.keys.filter({ !retainedURLs.contains($0) }) {
            previewTasks.removeValue(forKey: url)?.cancel()
        }
        siteMetadata = siteMetadata.filter { url, _ in
            return retainedURLs.contains(url)
        }
    }
    
    func configureFrequentlyVisitedSiteCell(_ cell: FrequentlyVisitedSiteCollectionViewCell, url: URL) {
        guard let site = frequentlyVisitedSite(url: url) else {
            return
        }
        
        cell.setUsesVibrantAppearance(usesVibrantAppearance)
        cell.configure(site: site, metadata: siteMetadata[url])
        requestMetadata(for: site)
    }
    
    func frequentlyVisitedSiteContextMenuConfiguration(url: URL, sourceView: UIView) -> UIContextMenuConfiguration? {
        guard let site = frequentlyVisitedSite(url: url) else {
            return nil
        }
        
        return FrequentlyVisitedSiteActions.configuration(
            for: site,
            openInNewTab: { [weak self] in
                self?.delegate?.homepageDidRequestOpenURL(site.url, disposition: .newTab)
            },
            openInNewPrivateTab: { [weak self] in
                self?.delegate?.homepageDidRequestOpenURL(site.url, disposition: .newPrivateTab)
            },
            shareLink: { [weak self, weak sourceView] url in
                guard let sourceView else {
                    return
                }
                
                self?.delegate?.homepageDidRequestShareURL(url, sourceView: sourceView)
            },
            removeLink: { [weak self] in
                self?.delegate?.homepageDidRequestHideFromSuggestions(siteID: site.id)
            }
        )
    }
    
    func selectFrequentlyVisitedSite(url: URL) {
        delegate?.homepageDidRequestOpenURL(url, disposition: .currentTab)
    }
    
    func releaseFrequentlyVisitedMetadata() {
        previewTasks.values.forEach { $0.cancel() }
        previewTasks.removeAll()
    }
    
    private func frequentlyVisitedSite(url: URL) -> HistorySiteSnapshot? {
        return frequentlyVisitedSites.first { $0.url == url }
    }
    
    // MARK: - Metadata
    
    private func requestMetadata(for site: HistorySiteSnapshot) {
        let url = site.url
        guard siteMetadata[url] == nil, previewTasks[url] == nil else { return }
        let allowNetwork = !isPrivateBrowsing
        previewTasks[url] = Task { @MainActor [weak self, metadataStore] in
            guard !Task.isCancelled else { return }
            let metadata = await metadataStore.metadata(for: url, allowNetwork: allowNetwork)
            guard let self, !Task.isCancelled else { return }
            self.previewTasks[url] = nil
            guard let metadata, let site = self.frequentlyVisitedSite(url: url) else { return }
            self.siteMetadata[url] = metadata
            guard let indexPath = self.dataSource.indexPath(for: .frequentlyVisitedSite(url)),
                  let cell = self.collectionView.cellForItem(at: indexPath) as? FrequentlyVisitedSiteCollectionViewCell else {
                return
            }
            
            cell.configure(site: site, metadata: metadata)
        }
    }
}
