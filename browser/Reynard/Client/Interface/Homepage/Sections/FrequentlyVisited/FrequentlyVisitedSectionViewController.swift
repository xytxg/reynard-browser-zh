//
//  FrequentlyVisitedSectionViewController.swift
//  Reynard
//
//  Created by Minh Ton on 24/6/26.
//

import UIKit

final class FrequentlyVisitedSectionViewController: UIViewController {
    private enum UX {
        static let horizontalInset: CGFloat = 2
        static let titleTopSpacing: CGFloat = 16
        static let titleBottomSpacing: CGFloat = 14
        static let titleFontSize: CGFloat = 20
        static let cardWidth: CGFloat = 150
        static let cardHeight: CGFloat = 120
        static let cardSpacing: CGFloat = 16
        static let shadowMargin: CGFloat = 20
    }
    
    private enum MetadataState {
        case loading(Task<Void, Never>)
        case loaded(SiteMetadataSnapshot)
        
        func cancelLoad() {
            guard case let .loading(task) = self else {
                return
            }
            
            task.cancel()
        }
    }
    
    private static let titleFont = BrowserStyle.heading(UX.titleFontSize)
    
    weak var delegate: HomepageSectionDelegate?
    
    private let allowNetwork: Bool
    private var reloadVersion = 0
    private var didLoadSites = false
    private let historyStore: HistoryStore
    private let metadataStore: SiteMetadataStore
    private var contentMode: HomepageContentMode = .embeddedNarrow
    private var sites: [HistorySiteSnapshot] = []
    private var metadataStatesByURL: [URL: MetadataState] = [:]
    private var cardViews: [FrequentlyVisitedSiteCardView] = []
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = FrequentlyVisitedSectionViewController.titleFont
        label.textColor = .label
        label.text = NSLocalizedString("Frequently Visited", comment: "")
        label.adjustsFontForContentSizeCategory = true
        return label
    }()
    
    private let scrollView: UIScrollView = {
        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.backgroundColor = .clear
        scrollView.showsHorizontalScrollIndicator = false
        return scrollView
    }()
    
    private let cardStackView: UIStackView = {
        let stackView = UIStackView()
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.alignment = .fill
        stackView.distribution = .fill
        stackView.spacing = UX.cardSpacing
        return stackView
    }()
    
    // MARK: - Lifecycle
    
    init(allowNetwork: Bool, historyStore: HistoryStore = .shared, metadataStore: SiteMetadataStore = .shared) {
        self.allowNetwork = allowNetwork
        self.historyStore = historyStore
        self.metadataStore = metadataStore
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        cancelMetadataLoads()
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        configureAppearance()
        configureHierarchy()
        configureConstraints()
        observeChanges()
        view.isHidden = true
        reloadSites()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
    }
    
    func setContentMode(_ contentMode: HomepageContentMode) {
        guard self.contentMode != contentMode else {
            return
        }
        
        self.contentMode = contentMode
        titleLabel.textColor = HomepageWallpaper.foregroundColor(for: contentMode)
    }
    
    // MARK: - Configuration
    
    private func configureAppearance() {
        view.backgroundColor = .clear
        titleLabel.textColor = HomepageWallpaper.foregroundColor(for: contentMode)
    }
    
    private func configureHierarchy() {
        view.addSubview(titleLabel)
        view.addSubview(scrollView)
        scrollView.addSubview(cardStackView)
    }
    
    private func configureConstraints() {
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: UX.titleTopSpacing),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: UX.horizontalInset),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -UX.horizontalInset),
            
            scrollView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: UX.titleBottomSpacing - UX.shadowMargin),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -UX.shadowMargin),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: UX.shadowMargin),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.heightAnchor.constraint(equalToConstant: UX.cardHeight + (UX.shadowMargin * 2)),
            
            cardStackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: UX.shadowMargin),
            cardStackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -UX.shadowMargin),
            cardStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: UX.shadowMargin),
            cardStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -UX.shadowMargin),
            cardStackView.heightAnchor.constraint(equalToConstant: UX.cardHeight),
        ])
    }
    
    private func observeChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(historyDidChange),
            name: .historyStoreDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(homepageSettingsDidChange),
            name: .homepageSettingsDidChange,
            object: nil
        )
    }
    
    // MARK: - History
    
    func site(for cardView: FrequentlyVisitedSiteCardView) -> HistorySiteSnapshot? {
        guard sites.indices.contains(cardView.tag) else {
            return nil
        }
        
        return sites[cardView.tag]
    }
    
    private func reloadSites() {
        reloadVersion &+= 1
        let version = reloadVersion
        let limit = Prefs.HomepageSettings.frequentlyVisitedSiteCount
        DispatchQueue.global(qos: .userInitiated).async { [weak self, historyStore] in
            let results = historyStore.frequentSites(limit: limit, minVisitCount: 3).items
            DispatchQueue.main.async { [weak self] in
                guard let self, self.reloadVersion == version else { return }
                self.applySites(results)
            }
        }
    }

    private func applySites(_ results: [HistorySiteSnapshot]) {
        let previous = sites
        sites = results
        guard !didLoadSites || !previous.elementsEqual(results, by: { $0.url == $1.url && $0.title == $1.title }) else { return }
        didLoadSites = true
        let retainedURLs = Set(sites.map(\.url))
        metadataStatesByURL = metadataStatesByURL.filter { url, state in
            if retainedURLs.contains(url) {
                return true
            }
            
            state.cancelLoad()
            return false
        }
        
        if allowNetwork { metadataStore.prune(keeping: sites.map(\.url)) }
        reloadCardViews(previous: previous)
        view.isHidden = sites.isEmpty
    }
    
    @objc private func historyDidChange() {
        reloadSites()
    }
    
    @objc private func homepageSettingsDidChange() {
        reloadSites()
    }
    
    // MARK: - Metadata
    
    private func metadata(for site: HistorySiteSnapshot) -> SiteMetadataSnapshot? {
        if case let .loaded(metadata) = metadataStatesByURL[site.url] {
            return metadata
        }
        
        loadMetadata(for: site.url)
        return nil
    }
    
    private func loadMetadata(for url: URL) {
        guard metadataStatesByURL[url] == nil else {
            return
        }
        
        let task = Task { @MainActor [weak self, metadataStore, allowNetwork] in
            guard !Task.isCancelled else { return }
            let metadata = await metadataStore.metadata(for: url, allowNetwork: allowNetwork)
            guard let self, !Task.isCancelled else { return }
            guard let metadata,
                  let index = self.sites.firstIndex(where: { $0.url == url }),
                  self.cardViews.indices.contains(index) else {
                self.metadataStatesByURL[url] = nil
                return
            }
            self.metadataStatesByURL[url] = .loaded(metadata)
            self.cardViews[index].configure(site: self.sites[index], metadata: metadata)
        }

        metadataStatesByURL[url] = .loading(task)
    }
    
    private func cancelMetadataLoads() {
        metadataStatesByURL.values.forEach { $0.cancelLoad() }
    }
    
    // MARK: - Layout
    
    private func reloadCardViews(previous: [HistorySiteSnapshot]) {
        while cardViews.count > sites.count {
            cardViews.removeLast().removeFromSuperview()
        }
        for (index, site) in sites.enumerated() {
            if !cardViews.indices.contains(index) {
                let card = FrequentlyVisitedSiteCardView()
                card.tag = index
                card.translatesAutoresizingMaskIntoConstraints = false
                card.addTarget(self, action: #selector(handleCardTap(_:)), for: .touchUpInside)
                card.addInteraction(UIContextMenuInteraction(delegate: self))
                cardStackView.addArrangedSubview(card)
                NSLayoutConstraint.activate([
                    card.widthAnchor.constraint(equalToConstant: UX.cardWidth),
                    card.heightAnchor.constraint(equalToConstant: UX.cardHeight),
                ])
                cardViews.append(card)
            }
            if previous.indices.contains(index), previous[index].url == site.url,
               previous[index].title == site.title { continue }
            cardViews[index].configure(site: site, metadata: metadata(for: site))
        }
    }

    // MARK: - Actions
    
    @objc private func handleCardTap(_ sender: FrequentlyVisitedSiteCardView) {
        guard sites.indices.contains(sender.tag) else {
            return
        }
        
        delegate?.homepageSection(self, didRequestOpenURL: sites[sender.tag].url, disposition: .currentTab)
    }
}
