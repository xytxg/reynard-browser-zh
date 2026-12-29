import UIKit

enum BrowserStyle {
    static let accent = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.32, green: 0.86, blue: 0.78, alpha: 1)
            : UIColor(red: 0.0, green: 0.40, blue: 0.37, alpha: 1)
    }
    static let privateAccent = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.78, green: 0.72, blue: 1, alpha: 1)
            : UIColor(red: 0.36, green: 0.25, blue: 0.65, alpha: 1)
    }
    static let canvas = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.055, green: 0.075, blue: 0.082, alpha: 1)
            : UIColor(red: 0.946, green: 0.962, blue: 0.962, alpha: 1)
    }

    static func tint(isPrivate: Bool) -> UIColor {
        isPrivate ? privateAccent : accent
    }

    static func heading(_ size: CGFloat, style: UIFont.TextStyle = .title2) -> UIFont {
        let descriptor = UIFont.systemFont(ofSize: size, weight: .bold).fontDescriptor
        let font = UIFont(descriptor: descriptor.withDesign(.rounded) ?? descriptor, size: size)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
    }
}
