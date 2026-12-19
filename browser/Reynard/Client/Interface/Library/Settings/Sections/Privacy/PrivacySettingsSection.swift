//
//  PrivacySettingsSection.swift
//  Reynard
//
//  Created by Minh Ton on 18/6/26.
//

import UIKit

enum PrivacySettingsSection {
    static let links: [SettingsLink] = [
        SettingsLink(
            NSLocalizedString("Tracking Protection", comment: ""),
            "shield", "跟踪 追踪保护 隐私 tracking protection",
            destination: { TrackingProtectionPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Website Permissions", comment: ""),
            "lock", "权限 相机 麦克风 定位 通知 website permissions camera",
            destination: { SitePermissionsViewController() }
        ),
        SettingsLink(
            NSLocalizedString("HTTPS-Only Mode", tableName: "SettingsLocalizable", comment: ""),
            "lock.shield", "仅限 HTTPS 安全 https only",
            destination: { HTTPSOnlyModePreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("DNS over HTTPS", tableName: "SettingsLocalizable", comment: ""),
            "network", "加密 DNS 解析 DoH DNS over HTTPS",
            destination: { DNSOverHTTPSPreferencesViewController() }
        ),
    ]
}
