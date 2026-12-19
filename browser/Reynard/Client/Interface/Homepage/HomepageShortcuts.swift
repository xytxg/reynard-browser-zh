import UIKit

/// The header is only installed on a real start page. The address bar's
/// popover, folder drill-down and keyboard overlay keep their compact layout.
final class HomepageShortcuts: UIView {
    var onSearch: (() -> Void)?
    var onLibrary: ((LibrarySection) -> Void)?
    var onChooseEngine: ((UIView) -> Void)?

    private let landscape = HorizonView()
    private let title = UILabel()
    private let engineButton = UIButton(type: .system)
    private let searchButton = UIButton(type: .system)
    private let links = UIStackView()
    private let historyShortcut = Shortcut(section: .history)

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerCurve = .continuous
        layer.cornerRadius = 26
        clipsToBounds = true
        backgroundColor = .secondarySystemGroupedBackground

        landscape.translatesAutoresizingMaskIntoConstraints = false
        addSubview(landscape)
        title.font = BrowserStyle.heading(31, style: .title1)
        title.textColor = .white
        title.adjustsFontForContentSizeCategory = true
        title.numberOfLines = 0
        title.accessibilityTraits = .header
        title.translatesAutoresizingMaskIntoConstraints = false
        landscape.addSubview(title)

        let field = UIStackView()
        field.translatesAutoresizingMaskIntoConstraints = false
        field.alignment = .center
        field.spacing = 6
        let surface = UIView()
        surface.translatesAutoresizingMaskIntoConstraints = false
        surface.layer.cornerCurve = .continuous
        surface.layer.cornerRadius = 18
        surface.backgroundColor = .secondarySystemGroupedBackground
        addSubview(surface)
        surface.addSubview(field)
        let lens = UIImageView(image: UIImage(named: "reynard.magnifyingglass"))
        lens.contentMode = .scaleAspectFit
        lens.isAccessibilityElement = false
        field.addArrangedSubview(lens)
        searchButton.setTitle(AddressBar.placeholderText, for: .normal)
        searchButton.setTitleColor(.secondaryLabel, for: .normal)
        searchButton.contentHorizontalAlignment = .leading
        searchButton.titleLabel?.font = .preferredFont(forTextStyle: .body)
        searchButton.titleLabel?.lineBreakMode = .byTruncatingTail
        searchButton.titleLabel?.adjustsFontForContentSizeCategory = true
        searchButton.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        searchButton.addTarget(self, action: #selector(search), for: .touchUpInside)
        field.addArrangedSubview(searchButton)
        let divider = UIView()
        divider.backgroundColor = .separator
        field.addArrangedSubview(divider)
        engineButton.titleLabel?.font = .preferredFont(forTextStyle: .subheadline)
        engineButton.titleLabel?.adjustsFontForContentSizeCategory = true
        engineButton.titleLabel?.lineBreakMode = .byTruncatingTail
        engineButton.accessibilityLabel = NSLocalizedString("Search Engine", comment: "")
        engineButton.addTarget(self, action: #selector(chooseEngine), for: .touchUpInside)
        engineButton.setContentHuggingPriority(.required, for: .horizontal)
        field.addArrangedSubview(engineButton)

        links.translatesAutoresizingMaskIntoConstraints = false
        links.distribution = .fillEqually
        addSubview(links)
        for section in LibrarySection.allCases {
            let shortcut = section == .history ? historyShortcut : Shortcut(section: section)
            shortcut.addTarget(self, action: #selector(openSection(_:)), for: .touchUpInside)
            links.addArrangedSubview(shortcut)
        }

        NSLayoutConstraint.activate([
            landscape.topAnchor.constraint(equalTo: topAnchor),
            landscape.leadingAnchor.constraint(equalTo: leadingAnchor),
            landscape.trailingAnchor.constraint(equalTo: trailingAnchor),
            title.leadingAnchor.constraint(equalTo: landscape.leadingAnchor, constant: 20),
            title.topAnchor.constraint(equalTo: landscape.topAnchor, constant: 21),
            title.widthAnchor.constraint(equalTo: landscape.widthAnchor, multiplier: 0.64),
            surface.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 23),
            surface.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            surface.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            surface.bottomAnchor.constraint(equalTo: landscape.bottomAnchor, constant: -14),
            field.leadingAnchor.constraint(equalTo: surface.leadingAnchor, constant: 12),
            field.trailingAnchor.constraint(equalTo: surface.trailingAnchor, constant: -10),
            field.topAnchor.constraint(equalTo: surface.topAnchor, constant: 1),
            field.bottomAnchor.constraint(equalTo: surface.bottomAnchor, constant: -1),
            lens.widthAnchor.constraint(equalToConstant: 20),
            lens.heightAnchor.constraint(equalToConstant: 20),
            divider.widthAnchor.constraint(equalToConstant: 0.5),
            divider.heightAnchor.constraint(equalToConstant: 18),
            searchButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            engineButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            engineButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
            engineButton.widthAnchor.constraint(lessThanOrEqualTo: field.widthAnchor, multiplier: 0.41),
            links.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            links.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            links.topAnchor.constraint(equalTo: landscape.bottomAnchor, constant: 2),
            links.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
        ])
        // Keep the decorative icon part of the same tap target.
        lens.isUserInteractionEnabled = true
        lens.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(search)))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func apply(isPrivate: Bool) {
        landscape.isPrivate = isPrivate
        if isPrivate, historyShortcut.superview != nil {
            historyShortcut.removeFromSuperview()
        } else if !isPrivate, historyShortcut.superview == nil,
                  let index = LibrarySection.allCases.firstIndex(of: .history) {
            links.insertArrangedSubview(historyShortcut, at: index)
        }
        tintColor = BrowserStyle.tint(isPrivate: isPrivate)
        title.text = isPrivate ? NSLocalizedString("Private Browsing", comment: "") : "Reynard"
        let name = Prefs.SearchSettings.searchEngine.displayName
        engineButton.setTitle(name, for: .normal)
        engineButton.accessibilityValue = name
    }

    @objc private func search() { onSearch?() }
    @objc private func chooseEngine() { onChooseEngine?(engineButton) }
    @objc private func openSection(_ sender: Shortcut) { onLibrary?(sender.section) }

    private final class Shortcut: UIControl {
        let section: LibrarySection

        init(section: LibrarySection) {
            self.section = section
            super.init(frame: .zero)
            let image = UIImageView(image: UIImage(named: section.symbolName)?.withRenderingMode(.alwaysTemplate))
            image.contentMode = .scaleAspectFit
            let caption = UILabel()
            caption.text = section.title
            caption.font = .preferredFont(forTextStyle: .caption1)
            caption.adjustsFontForContentSizeCategory = true
            caption.textAlignment = .center
            caption.numberOfLines = 2
            caption.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let stack = UIStackView(arrangedSubviews: [image, caption])
            stack.translatesAutoresizingMaskIntoConstraints = false
            stack.axis = .vertical
            stack.alignment = .center
            stack.spacing = 6
            stack.isUserInteractionEnabled = false
            addSubview(stack)
            NSLayoutConstraint.activate([
                image.heightAnchor.constraint(equalToConstant: 22),
                image.widthAnchor.constraint(equalToConstant: 24),
                stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
                stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
                stack.centerYAnchor.constraint(equalTo: centerYAnchor),
                stack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 12),
                stack.topAnchor.constraint(equalTo: topAnchor, constant: 12).withPriority(.defaultHigh),
            ])
            isAccessibilityElement = true
            accessibilityLabel = section.title
            accessibilityTraits = .button
        }

        override var isHighlighted: Bool {
            didSet { alpha = isHighlighted ? 0.45 : 1 }
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    }
}

/// Vector landscape. Only redraws on a size, appearance or mode change.
private final class HorizonView: UIView {
    var isPrivate = false {
        didSet { if oldValue != isPrivate { setNeedsDisplay() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
        isOpaque = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width
        let h = bounds.height
        let sky = isPrivate ? [0x241E48, 0x62539B] : [0x0A383D, 0x29887E]
        func ink(_ hex: Int) -> UIColor {
            UIColor(red: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                    blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: sky.map { ink($0).cgColor } as CFArray, locations: nil) {
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: w, y: h * 0.45), options: [.drawsAfterEndLocation])
        }
        let radius = min(34, w * 0.082)
        let center = CGPoint(x: w * 0.81, y: 23 + radius)
        let sun = UIBezierPath(arcCenter: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        if isPrivate {
            context.saveGState()
            sun.addClip()
            sun.append(UIBezierPath(arcCenter: CGPoint(x: center.x + 10, y: center.y - 9),
                                    radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: true))
            sun.usesEvenOddFillRule = true
        }
        ink(isPrivate ? 0xE2DBFF : 0xFFCF88).setFill()
        sun.fill()
        if isPrivate { context.restoreGState() }

        func ridge(_ hex: Int, _ points: [(CGFloat, CGFloat)]) {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 0, y: h))
            for (x, y) in points { path.addLine(to: CGPoint(x: w * x, y: h * y)) }
            path.addLine(to: CGPoint(x: w, y: h))
            path.close()
            ink(hex).setFill()
            path.fill()
        }
        ridge(isPrivate ? 0x534987 : 0x35877D,
              [(0, 0.65), (0.48, 0.53), (0.64, 0.29), (0.78, 0.44), (0.95, 0.24), (1, 0.29)])
        ridge(isPrivate ? 0x40346F : 0x18605E,
              [(0, 0.54), (0.26, 0.47), (0.51, 0.58), (0.68, 0.41), (0.81, 0.48), (1, 0.31)])
        ridge(isPrivate ? 0x2C2452 : 0x0B484A,
              [(0, 0.59), (0.42, 0.50), (0.66, 0.60), (0.86, 0.49), (1, 0.41)])
    }
}
