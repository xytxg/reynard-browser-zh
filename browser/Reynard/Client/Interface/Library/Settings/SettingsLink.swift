import UIKit

/// The same value drives display, filtering and navigation, even after the
/// visible rows change order. Destinations are constructed only on selection.
struct SettingsLink {
    let title: String
    let symbol: String
    let keywords: String
    let subtitle: (() -> String)?
    let open: (UIViewController) -> Void

    init(_ title: String, _ symbol: String, _ keywords: String,
         subtitle: (() -> String)? = nil, open: @escaping (UIViewController) -> Void) {
        self.title = title
        self.symbol = symbol
        self.keywords = keywords
        self.subtitle = subtitle
        self.open = open
    }

    init(_ title: String, _ symbol: String, _ keywords: String,
         subtitle: (() -> String)? = nil, destination: @escaping () -> UIViewController) {
        self.init(title, symbol, keywords, subtitle: subtitle, open: { controller in
            controller.navigationController?.pushViewController(destination(), animated: true)
        })
    }

    func cell(in table: UITableView, tint: UIColor) -> UITableViewCell {
        let identifier = "SettingsLink"
        let cell = table.dequeueReusableCell(withIdentifier: identifier)
            ?? SettingsTableViewCell(style: .subtitle, reuseIdentifier: identifier)
        cell.textLabel?.text = title
        cell.textLabel?.font = .preferredFont(forTextStyle: .body)
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.detailTextLabel?.text = subtitle?()
        cell.detailTextLabel?.font = .preferredFont(forTextStyle: .footnote)
        cell.detailTextLabel?.adjustsFontForContentSizeCategory = true
        cell.detailTextLabel?.numberOfLines = 0
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.imageView?.image = UIImage(systemName: symbol) ?? UIImage(systemName: "gear")
        cell.imageView?.tintColor = tint
        cell.accessoryType = .disclosureIndicator
        return cell
    }
}
