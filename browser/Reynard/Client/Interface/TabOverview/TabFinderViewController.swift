import UIKit

final class TabFinderViewController: UIViewController, UISearchBarDelegate, UITableViewDelegate, UITableViewDataSource {
    private let search = UISearchBar()
    private let filter = UISegmentedControl(items: [
        NSLocalizedString("All Tabs", tableName: "BrowserLocalizable", comment: ""),
        NSLocalizedString("Duplicates", tableName: "BrowserLocalizable", comment: ""),
        NSLocalizedString("Playing Audio", tableName: "BrowserLocalizable", comment: ""),
    ])
    private let table = UITableView(frame: .zero, style: .plain)
    private let empty = UILabel()
    private let directory: TabDirectory
    private let selectedID: UUID?
    private let isPrivate: Bool
    private let onSelect: (UUID) -> Void
    private var rows: [TabDirectory.Entry] = []

    init(directory: TabDirectory, selectedID: UUID?, isPrivate: Bool, onSelect: @escaping (UUID) -> Void) {
        self.directory = directory
        self.selectedID = selectedID
        self.isPrivate = isPrivate
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = isPrivate
            ? NSLocalizedString("Search Private Tabs", tableName: "BrowserLocalizable", comment: "")
            : NSLocalizedString("Search Tabs", tableName: "BrowserLocalizable", comment: "")
        let tint = BrowserStyle.tint(isPrivate: isPrivate)
        navigationController?.navigationBar.tintColor = tint
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancel))
        view.backgroundColor = BrowserStyle.canvas
        view.tintColor = tint
        search.delegate = self
        search.autocorrectionType = .no
        search.autocapitalizationType = .none
        search.spellCheckingType = .no
        search.searchBarStyle = .minimal
        search.placeholder = NSLocalizedString("Title, website or path", tableName: "BrowserLocalizable", comment: "")
        filter.selectedSegmentIndex = 0
        filter.addTarget(self, action: #selector(refresh), for: .valueChanged)
        table.rowHeight = UITableView.automaticDimension
        table.estimatedRowHeight = 62
        table.delegate = self
        table.dataSource = self
        table.keyboardDismissMode = .interactive
        table.backgroundColor = .clear
        empty.textAlignment = .center
        empty.numberOfLines = 0
        empty.font = .preferredFont(forTextStyle: .body)
        empty.adjustsFontForContentSizeCategory = true
        empty.textColor = .secondaryLabel
        empty.text = NSLocalizedString("No matching tabs", tableName: "BrowserLocalizable", comment: "")
        for component: UIView in [search, filter, table] {
            component.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(component)
        }
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            search.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 8),
            search.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -8),
            search.topAnchor.constraint(equalTo: safe.topAnchor),
            filter.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 4),
            filter.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            filter.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            table.topAnchor.constraint(equalTo: filter.bottomAnchor, constant: 12),
            table.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            table.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardMoved(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        refresh()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        search.becomeFirstResponder()
    }

    @objc private func keyboardMoved(_ notification: Notification) {
        guard let window = view.window,
              let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let local = table.convert(frame, from: window.screen.coordinateSpace)
        let overlap = local.maxY >= table.bounds.maxY ? table.bounds.intersection(local).height : 0
        table.contentInset.bottom = overlap
        table.verticalScrollIndicatorInsets.bottom = overlap
    }

    @objc private func cancel() { dismiss(animated: true) }

    @objc private func refresh() {
        let scope = TabDirectory.Scope(rawValue: filter.selectedSegmentIndex) ?? .all
        rows = directory.results(for: search.text ?? "", in: scope)
        table.backgroundView = rows.isEmpty ? empty : nil
        table.reloadData()
        table.setContentOffset(.zero, animated: false)
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) { refresh() }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        if let first = rows.first { select(first.id) }
    }

    private func select(_ id: UUID) {
        let callback = onSelect
        dismiss(animated: true) { callback(id) }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rows.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TabFinder")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "TabFinder")
        let entry = rows[indexPath.row]
        cell.textLabel?.text = entry.displayTitle
        cell.textLabel?.font = .preferredFont(forTextStyle: .headline)
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.detailTextLabel?.text = entry.host
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.detailTextLabel?.font = .preferredFont(forTextStyle: .subheadline)
        cell.detailTextLabel?.adjustsFontForContentSizeCategory = true
        cell.accessoryType = entry.id == selectedID ? .checkmark : .none
        cell.imageView?.image = UIImage(systemName: entry.isPlaying ? "speaker.2.fill" : "globe")
        cell.backgroundColor = .clear
        cell.accessibilityTraits = entry.id == selectedID ? [.button, .selected] : .button
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard rows.indices.contains(indexPath.row) else { return }
        select(rows[indexPath.row].id)
    }
}
