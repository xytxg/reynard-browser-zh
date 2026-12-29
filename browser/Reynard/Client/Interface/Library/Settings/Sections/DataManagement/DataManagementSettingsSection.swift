//
//  DataManagementSettingsSection.swift
//  Reynard
//
//  Created by Minh Ton on 22/10/26.
//

import UIKit

enum DataManagementSettingsSection {
    static let links: [SettingsLink] = [
        SettingsLink(
            NSLocalizedString("Import", comment: ""),
            "square.and.arrow.down", "书签 历史记录 导入 import bookmarks history",
            destination: { ImportPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Export", comment: ""),
            "square.and.arrow.up", "书签 历史记录 导出 export bookmarks history",
            destination: { ExportPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Clear Browsing Data", comment: ""),
            "trash", "清除 缓存 Cookie 网站数据 历史记录 下载 clear browsing data cache",
            destination: { ClearBrowsingDataViewController() }
        ),
    ]
}
