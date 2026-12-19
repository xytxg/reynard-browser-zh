//
//  GeneralSettingsSection.swift
//  Reynard
//
//  Created by Minh Ton on 18/6/26.
//

import UIKit

enum GeneralSettingsSection {
    static let links: [SettingsLink] = [
        SettingsLink(
            NSLocalizedString("Search", comment: ""),
            "magnifyingglass", "搜索引擎 搜索建议 联想 search engine Google 百度 Bing",
            subtitle: { Prefs.SearchSettings.searchEngine.displayName },
            destination: { SearchPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Appearance", comment: ""),
            "paintbrush", "外观 主题 深色 浅色 夜间 地址栏 工具栏 appearance dark theme toolbar",
            destination: { AppearancePreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Homepage", comment: ""),
            "house", "主页 首页 壁纸 快捷入口 收藏 常访 最近关闭 homepage wallpaper",
            destination: { HomepagePreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("New Tab", comment: ""),
            "plus.square.on.square", "新标签页 启动 new tab",
            destination: { NewTabPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Browsing", comment: ""),
            "safari", "浏览 阅读模式 缩放 桌面版 手势 链接 browsing reader zoom desktop",
            destination: { BrowsingPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Add-ons", comment: ""),
            "puzzlepiece.extension", "扩展 插件 附加组件 addons extensions",
            destination: { AddonsPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Languages", comment: ""),
            "globe", "语言 语言偏好 languages",
            destination: { LanguagesPreferencesViewController() }
        ),
        SettingsLink(
            NSLocalizedString("Default Browser", tableName: "SettingsLocalizable", comment: ""),
            "checkmark.circle", "默认浏览器 设置 default browser",
            subtitle: { DefaultBrowserSettings.statusText },
            open: { DefaultBrowserSettings.open(in: $0.view.window) }
        ),
    ]
}
