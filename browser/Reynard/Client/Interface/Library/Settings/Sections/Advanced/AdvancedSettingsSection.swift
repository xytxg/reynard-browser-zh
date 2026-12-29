//
//  AdvancedSettingsSection.swift
//  Reynard
//
//  Created by Minh Ton on 8/9/26.
//

import UIKit

enum AdvancedSettingsSection {
    static let links: [SettingsLink] = [
        SettingsLink(
            NSLocalizedString("Compatibility", comment: ""),
            "rectangle.on.rectangle", "兼容性 UA 用户代理 compatibility user agent",
            destination: { CompatibilityPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Developer", comment: ""),
            "hammer", "开发者 调试 developer debug",
            destination: { DeveloperPreferencesViewController() }
        ),
    ]
}
