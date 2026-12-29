//
//  BookmarkItemCell.swift
//  Reynard
//
//  Created by Minh Ton on 23/5/26.
//

import UIKit

final class BookmarkItemCell: UITableViewCell {
    private enum UX {
        static let iconSize: CGFloat = 26
        static let titleLeadingSpacing: CGFloat = 13
        static let titleToCountSpacing: CGFloat = 8
        static let separatorLeftInset: CGFloat = 56
        static let faviconCornerRadius: CGFloat = 6
    }
    
    static let reuseIdentifier = "BookmarkItemCell"
    
    private static let faviconStore = FaviconStore.shared
    
    private let itemIconView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = UX.faviconCornerRadius
        return imageView
    }()
    
    private let itemTitleLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .preferredFont(forTextStyle: .body)
        label.textColor = .label
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 1
        return label
    }()
    private let countLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .preferredFont(forTextStyle: .body)
        label.textColor = .secondaryLabel
        label.adjustsFontForContentSizeCategory = true
        label.textAlignment = .right
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        label.setContentHuggingPriority(.required, for: .horizontal)
        return label
    }()
    
    private var representedURL: URL?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        
        clipsToBounds = true
        contentView.clipsToBounds = true
        
        contentView.addSubview(itemIconView)
        contentView.addSubview(itemTitleLabel)
        contentView.addSubview(countLabel)
        
        NSLayoutConstraint.activate([
            itemIconView.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            itemIconView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            itemIconView.widthAnchor.constraint(equalToConstant: UX.iconSize),
            itemIconView.heightAnchor.constraint(equalToConstant: UX.iconSize),
            
            itemTitleLabel.leadingAnchor.constraint(equalTo: itemIconView.trailingAnchor, constant: UX.titleLeadingSpacing),
            itemTitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: countLabel.leadingAnchor, constant: -UX.titleToCountSpacing),
            itemTitleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            
            countLabel.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            countLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
        
        separatorInset.left = UX.separatorLeftInset
        applyIcon(UIImage(named: "reynard.globe"), tintColor: .secondaryLabel)
    }
    
    // MARK: - Reuse And Layout
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        LibrarySharedUtils.alignSeparatorWithReadableContent(in: self)
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        representedURL = nil
        itemTitleLabel.text = nil
        countLabel.text = nil
        countLabel.isHidden = true
        applyIcon(UIImage(named: "reynard.globe"), tintColor: .secondaryLabel)
    }
    
    // MARK: - Configuration
    
    func configure(folder: BookmarkFolderSnapshot) {
        representedURL = nil
        itemTitleLabel.text = folder.isProtected && folder.title == "Favorites" ? NSLocalizedString("Favorites", comment: "") : folder.title
        countLabel.text = "\(folder.childCount)"
        countLabel.isHidden = false
        
        if folder.isProtected && folder.title == "Favorites" {
            applyIcon(UIImage(named: "reynard.star"), tintColor: .systemOrange)
        } else {
            applyIcon(UIImage(named: "reynard.folder"), tintColor: BrowserStyle.accent)
        }
    }
    
    func configure(bookmark: BookmarkSnapshot) {
        representedURL = bookmark.url
        itemTitleLabel.text = bookmark.title
        countLabel.text = nil
        countLabel.isHidden = true
        
        applyIcon(UIImage(named: "reynard.globe"), tintColor: .secondaryLabel)
        let expectedURL = bookmark.url
        Self.faviconStore.readCachedFavicon(for: expectedURL) { [weak self] image in
            guard let self, self.representedURL == expectedURL, let image else { return }
            self.applyIcon(image, tintColor: nil)
        }
    }
    
    private func applyIcon(_ image: UIImage?, tintColor: UIColor?) {
        itemIconView.image = image
        itemIconView.tintColor = tintColor
    }
}
