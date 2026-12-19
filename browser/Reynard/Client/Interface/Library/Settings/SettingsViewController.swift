//
//  SettingsViewController.swift
//  Reynard
//
//  Created by Minh Ton on 18/6/26.
//

import UIKit

final class SettingsViewController: SettingsTableViewController {
    enum Section: Int, CaseIterable {
        case general, privacy, dataManagement, updates, jit, advanced, about

        var links: [SettingsLink] {
            switch self {
            case .general: return GeneralSettingsSection.links
            case .privacy: return PrivacySettingsSection.links
            case .dataManagement: return DataManagementSettingsSection.links
            case .advanced: return AdvancedSettingsSection.links
            default: return []
            }
        }

        var keywords: String {
            switch self {
            case .updates: return "更新 升级 版本 release updates"
            case .jit: return "JIT 性能 配对 pairing"
            case .about: return "关于 版本 内核 源码 支持 Gecko about version GitHub"
            case .privacy: return "隐私 privacy"
            case .dataManagement: return "数据管理 data"
            case .general: return "通用 general"
            case .advanced: return "高级 advanced"
            }
        }

        var accent: UIColor {
            switch self {
            case .privacy: return BrowserStyle.privateAccent
            case .dataManagement: return .systemBlue
            case .advanced: return .systemOrange
            default: return BrowserStyle.accent
            }
        }

        var text: SettingsSectionText {
            switch self {
            case .updates:
                let title = BrowserUpdates.shared.hasUpdate ?
                NSLocalizedString("Update Available", comment: "") :
                NSLocalizedString("App Updates", comment: "")
                return SettingsSectionText(headerTitle: title)
            case .jit:
                return SettingsSectionText(headerTitle: NSLocalizedString("JIT", comment: ""))
            case .general:
                return SettingsSectionText(headerTitle: NSLocalizedString("General", comment: ""))
            case .privacy:
                return SettingsSectionText(headerTitle: NSLocalizedString("Privacy", comment: ""))
            case .dataManagement:
                return SettingsSectionText(headerTitle: NSLocalizedString("Data Management", comment: ""))
            case .advanced:
                return SettingsSectionText(headerTitle: NSLocalizedString("Advanced", comment: ""))
            case .about:
                return SettingsSectionText(headerTitle: NSLocalizedString("About", comment: ""))
            }
        }
    }

    private let updatesSection = UpdatesSettingsSection()
    private let jitSection = JITSettingsSection()
    private let aboutSection = AboutSettingsSection()
    private let searchBar = UISearchBar()
    private var displayedSections: [Section] = []
    private var linksBySection: [Section: [SettingsLink]] = [:]
    private let unsandboxed = getEntitlementValue("com.apple.private.security.no-sandbox")

    private var allowUpdate: Bool {
        !unsandboxed || updatesSection.installedThroughTrollStore
    }

    private func rebuildIndex() {
        let query = SettingsQuery(searchBar.text ?? "")
        var groups = Section.allCases.filter { !unsandboxed || $0 != .jit }
        if BrowserUpdates.shared.hasUpdate {
            groups.removeAll { $0 == .updates }
            groups.insert(.updates, at: 0)
        }
        linksBySection.removeAll(keepingCapacity: true)
        displayedSections = groups.filter { section in
            let heading = (section.text.headerTitle ?? "") + " " + section.keywords
            if section.links.isEmpty { return query.matches(heading) }
            let matches = section.links.filter {
                query.matches(heading + " " + $0.title + " " + $0.keywords)
            }
            linksBySection[section] = matches
            return !matches.isEmpty
        }
        if displayedSections.isEmpty {
            let message = UILabel()
            message.textAlignment = .center
            message.textColor = .secondaryLabel
            message.font = .preferredFont(forTextStyle: .body)
            message.text = NSLocalizedString("No matching settings", tableName: "BrowserLocalizable", comment: "")
            tableView.backgroundView = message
        } else {
            tableView.backgroundView = nil
        }
        tableView.reloadData()
    }

    // MARK: - Lifecycle

    init() {
        super.init(style: .insetGrouped)
        configureViewController()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        searchBar.placeholder = NSLocalizedString("Search Settings", tableName: "BrowserLocalizable", comment: "")
        searchBar.searchBarStyle = .minimal
        searchBar.autocorrectionType = .no
        searchBar.autocapitalizationType = .none
        searchBar.delegate = self
        searchBar.sizeToFit()
        tableView.tableHeaderView = searchBar
        tableView.estimatedRowHeight = 52
        tableView.tintColor = BrowserStyle.accent
        observeJITMode()
        observeAppUpdateState()
        jitSection.refreshDisplayedState()
        rebuildIndex()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        jitSection.refreshDisplayedState()
        rebuildIndex()
    }

    // MARK: - Table Data Source

    override func numberOfSections(in tableView: UITableView) -> Int {
        displayedSections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard displayedSections.indices.contains(section) else {
            return 0
        }

        switch displayedSections[section] {
        case .updates:
            return updatesSection.rowCount(allowUpdate: allowUpdate)
        case .jit:
            return jitSection.rowCount
        case .general, .privacy, .dataManagement, .advanced:
            return linksBySection[displayedSections[section]]?.count ?? 0
        case .about:
            return aboutSection.rowCount
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard displayedSections.indices.contains(indexPath.section) else {
            return UITableViewCell()
        }

        switch displayedSections[indexPath.section] {
        case .updates:
            return updatesSection.cell(
                at: indexPath.row,
                allowUpdate: allowUpdate,
                tintColor: view.tintColor
            )
        case .jit:
            return jitSection.cell(at: indexPath.row, tintColor: view.tintColor)
        case .general, .privacy, .dataManagement, .advanced:
            let group = displayedSections[indexPath.section]
            guard let link = linksBySection[group]?[safe: indexPath.row] else { return UITableViewCell() }
            return link.cell(in: tableView, tint: group.accent)
        case .about:
            let cell = aboutSection.cell(at: indexPath.row)
            if aboutSection.isAppVersionRow(at: indexPath.row) {
                let gestureRecognizer = UITapGestureRecognizer(
                    target: self,
                    action: #selector(revealExperimentalFeatures(_:))
                )
                gestureRecognizer.numberOfTapsRequired = 10
                cell.addGestureRecognizer(gestureRecognizer)
            }
            return cell
        }
    }

    // MARK: - Table Delegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        defer { tableView.deselectRow(at: indexPath, animated: true) }
        guard displayedSections.indices.contains(indexPath.section) else {
            return
        }

        switch displayedSections[indexPath.section] {
        case .updates:
            updatesSection.selectRow(
                at: indexPath.row,
                allowUpdate: allowUpdate,
                from: self
            ) { [weak self] in
                self?.rebuildIndex()
            }
        case .jit:
            jitSection.selectRow(at: indexPath.row, from: self)
        case .general, .privacy, .dataManagement, .advanced:
            let group = displayedSections[indexPath.section]
            searchBar.resignFirstResponder()
            linksBySection[group]?[safe: indexPath.row]?.open(self)
        case .about:
            aboutSection.selectRow(at: indexPath.row, from: self)
        }
    }

    override func sectionText(for section: Int) -> SettingsSectionText {
        guard displayedSections.indices.contains(section) else {
            return SettingsSectionText()
        }
        return displayedSections[section].text
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        guard displayedSections.indices.contains(section) else {
            return nil
        }

        switch displayedSections[section] {
        case .updates:
            return updatesSection.footerView(allowUpdate: allowUpdate)
        case .jit:
            return jitSection.footerView()
        default:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        guard displayedSections.indices.contains(indexPath.section),
              displayedSections[indexPath.section] == .updates else {
            return UITableView.automaticDimension
        }

        return updatesSection.rowHeight(at: indexPath.row, allowUpdate: allowUpdate, in: tableView)
    }

    // MARK: - View Setup

    private func configureViewController() {
        title = NSLocalizedString("Settings", comment: "")
        jitSection.attach(to: self)
    }

    private func observeJITMode() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(syncJITModeBanner(_:)),
            name: .jitlessModeDidActivate,
            object: nil
        )
    }

    private func observeAppUpdateState() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(syncAppUpdateState(_:)),
            name: .appUpdateStateDidChange,
            object: nil
        )
    }

    @objc private func syncJITModeBanner(_ notification: Notification) {
        jitSection.refreshDisplayedState()
        rebuildIndex()
    }

    @objc private func syncAppUpdateState(_ notification: Notification) {
        rebuildIndex()
    }

    @objc private func revealExperimentalFeatures(_ gestureRecognizer: UITapGestureRecognizer) {
        guard gestureRecognizer.state == .ended,
              aboutSection.revealExperimentalFeatures(),
              let section = displayedSections.firstIndex(of: .about) else {
            return
        }

        tableView.insertRows(
            at: [IndexPath(row: 0, section: section)],
            with: .automatic
        )
    }

}

// MARK: - UIDocumentPickerDelegate

extension SettingsViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else {
            return
        }

        jitSection.savePairingFile(from: url)
    }
}

extension SettingsViewController: UISearchBarDelegate {
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        rebuildIndex()
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}
