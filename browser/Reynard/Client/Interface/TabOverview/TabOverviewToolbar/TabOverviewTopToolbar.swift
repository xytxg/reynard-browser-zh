//
//  TabOverviewTopToolbar.swift
//  Reynard
//
//  Created by Minh Ton on 10/6/26.
//

import UIKit

final class TabOverviewTopToolbar: UIView {
    private enum UX {
        static let toolbarContentHorizontalInset: CGFloat = 32
        static let actionControlsWidth: CGFloat = 198
        static let actionButtonSpacing: CGFloat = 10
        static let actionControlsTopOffset: CGFloat = 38
        static let tabModeControlHeight: CGFloat = 32
        static let tabModeControlMaximumWidth: CGFloat = 375
        static let modeControlToActionControlsSpacing: CGFloat = 16
    }
    
    var onClearTabs: (() -> Void)?
    var onClearTabsOlderThan: ((TabOverviewClearTabsMenu.Age) -> Void)?
    var onSearch: (() -> Void)?
    var onAddTab: (() -> Void)?
    var onDone: (() -> Void)?
    var onTabModeChange: ((TabOverview.Mode) -> Void)?
    
    private let clearTabsButton = TabOverviewToolbarButton(action: .clear)
    private let searchButton = TabOverviewToolbarButton(action: .search)
    private let addTabButton = TabOverviewToolbarButton(action: .add)
    private let doneButton = TabOverviewToolbarButton(action: .done)
    private lazy var actionButtonStackView = UIStackView(arrangedSubviews: [clearTabsButton, searchButton, addTabButton, doneButton])
    private lazy var liquidGlassActionToolbar = makeLiquidGlassActionToolbar()
    private let tabModeControl = UISegmentedControl(items: [NSLocalizedString("Private", comment: ""), NSLocalizedString("0 Tabs", comment: "")])
    private var clearTabsMenuMode: Int?
    private var clearTabsMenuTabCount: Int?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        configureAppearance()
        configureHierarchy()
        configureConstraints()
        configureActions()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func setMode(_ mode: TabOverview.Mode) {
        tabModeControl.selectedSegmentIndex = mode.rawValue
        tabModeControl.selectedSegmentTintColor = BrowserStyle.tint(isPrivate: mode == .privateTabs)
        tabModeControl.setTitleTextAttributes([.foregroundColor: UIColor.systemBackground], for: .selected)
    }
    
    func apply(tabCount: Int, visibleTabCount: Int, hasVisibleTab: Bool) {
        tabModeControl.setTitle(
            String.localizedStringWithFormat(NSLocalizedString("%d Tabs", comment: "Tab count"), tabCount),
            forSegmentAt: TabOverview.Mode.regularTabs.rawValue
        )
        doneButton.setActionEnabled(hasVisibleTab)
        if #available(iOS 26.0, *) {
            liquidGlassActionToolbar.items?.last?.isEnabled = hasVisibleTab
        }
        let menuMode = tabModeControl.selectedSegmentIndex
        guard visibleTabCount != clearTabsMenuTabCount || menuMode != clearTabsMenuMode else { return }
        clearTabsMenuTabCount = visibleTabCount
        clearTabsMenuMode = menuMode
        let clearTabsMenu = TabOverviewClearTabsMenu.make(
            tabCount: visibleTabCount,
            onClearTabs: { [weak self] in
                guard let self, self.tabModeControl.selectedSegmentIndex == menuMode else { return }
                self.onClearTabs?()
            },
            onClearTabsOlderThan: { [weak self] age in
                guard let self, self.tabModeControl.selectedSegmentIndex == menuMode else { return }
                self.onClearTabsOlderThan?(age)
            }
        )
        clearTabsButton.installMenu(clearTabsMenu)

    }
    
    private func configureAppearance() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = BrowserStyle.canvas
        actionButtonStackView.translatesAutoresizingMaskIntoConstraints = false
        actionButtonStackView.axis = .horizontal
        actionButtonStackView.alignment = .center
        actionButtonStackView.distribution = .fill
        actionButtonStackView.spacing = UX.actionButtonSpacing
        tabModeControl.translatesAutoresizingMaskIntoConstraints = false
        setMode(.regularTabs)
    }
    
    private func configureHierarchy() {
        if #available(iOS 26.0, *) {
            addSubview(liquidGlassActionToolbar)
        } else {
            addSubview(actionButtonStackView)
        }
        addSubview(tabModeControl)
    }
    
    private func configureConstraints() {
        let actionControlsView: UIView
        if #available(iOS 26.0, *) {
            actionControlsView = liquidGlassActionToolbar
        } else {
            actionControlsView = actionButtonStackView
        }
        let tabModeMaximumWidthConstraint = tabModeControl.widthAnchor.constraint(equalToConstant: UX.tabModeControlMaximumWidth)
        tabModeMaximumWidthConstraint.priority = .defaultHigh
        NSLayoutConstraint.activate([
            actionControlsView.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -UX.toolbarContentHorizontalInset),
            actionControlsView.widthAnchor.constraint(equalToConstant: UX.actionControlsWidth),
            actionControlsView.centerYAnchor.constraint(equalTo: topAnchor, constant: UX.actionControlsTopOffset),
            tabModeControl.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: UX.toolbarContentHorizontalInset),
            tabModeControl.trailingAnchor.constraint(lessThanOrEqualTo: actionControlsView.leadingAnchor, constant: -UX.modeControlToActionControlsSpacing),
            tabModeControl.centerYAnchor.constraint(equalTo: actionControlsView.centerYAnchor),
            tabModeControl.heightAnchor.constraint(equalToConstant: UX.tabModeControlHeight),
            tabModeMaximumWidthConstraint,
        ])
    }
    
    private func configureActions() {
        searchButton.addTarget(self, action: #selector(searchTapped), for: .touchUpInside)
        addTabButton.addTarget(self, action: #selector(addTabButtonTapped), for: .touchUpInside)
        doneButton.addTarget(self, action: #selector(doneTapped), for: .touchUpInside)
        tabModeControl.addTarget(self, action: #selector(tabModeControlChanged), for: .valueChanged)
    }
    
    private func makeLiquidGlassActionToolbar() -> UIToolbar {
        let toolbar = UIToolbar()
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        let clearTabsItem = UIBarButtonItem(barButtonSystemItem: .trash, target: nil, action: nil)
        let searchItem = UIBarButtonItem(barButtonSystemItem: .search, target: self, action: #selector(searchTapped))
        searchItem.accessibilityLabel = NSLocalizedString("Search Tabs", tableName: "BrowserLocalizable", comment: "")
        searchItem.tintColor = BrowserStyle.accent
        let middleSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        let addTabItem = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addTabButtonTapped))
        let doneItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(doneTapped))
        let leadingFlexibleSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        let trailingFlexibleSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        clearTabsItem.tintColor = .label
        addTabItem.tintColor = .label
        doneItem.tintColor = BrowserStyle.accent
        if #available(iOS 26.0, *) {
            middleSpace.hidesSharedBackground = false
            leadingFlexibleSpace.hidesSharedBackground = false
            trailingFlexibleSpace.hidesSharedBackground = false
        }
        toolbar.items = [
            clearTabsItem,
            leadingFlexibleSpace,
            searchItem,
            middleSpace,
            addTabItem,
            trailingFlexibleSpace,
            doneItem,
        ]
        return toolbar
    }
    
    @objc private func searchTapped() { onSearch?() }
    @objc private func addTabButtonTapped() { onAddTab?() }
    @objc private func doneTapped() { onDone?() }
    @objc private func tabModeControlChanged() {
        onTabModeChange?(TabOverview.Mode(rawValue: tabModeControl.selectedSegmentIndex) ?? .regularTabs)
    }
}
