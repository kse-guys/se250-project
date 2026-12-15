import Combine
import UIKit

/// The History tab: every entry grouped by week, with search, a tag filter, swipe to delete and
/// tap to edit (Vika's ADR 001 and 002). The view model groups and filters; this controller turns
/// the weeks into a diffable snapshot and opens the edit form through the injected factory
/// (Olesia's ADR 009). A segmented control switches to the mood calendar (ADR 003).
final class HistoryViewController: UIViewController {
    private let viewModel: HistoryViewModel
    private let makeEntryForm: EntryFormFactory
    private let calendarController: MoodCalendarViewController
    private var subscription: AnyCancellable?
    private let modeControl = UISegmentedControl(items: ["List", "Calendar"])

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private lazy var dataSource = makeDataSource()
    private let searchController = UISearchController(searchResultsController: nil)
    private let filterButton = UIBarButtonItem()

    private let statusView = UIStackView()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    private let statusImage = UIImageView()
    private let statusTitle = UILabel()
    private let statusMessage = UILabel()
    private lazy var clearFiltersButton = makeClearFiltersButton()

    /// The entries and week titles of the last snapshot, so cells and headers can be configured
    /// from ids, and an edited entry can be reconfigured in place.
    private var entriesByID: [MoodEntry.ID: MoodEntry] = [:]
    private var weekTitles: [Date: String] = [:]
    private var hasAppliedSnapshot = false
    private var renderedTags: Set<MoodTag>?
    private var isShowingError = false

    init(viewModel: HistoryViewModel, calendarViewModel: MoodCalendarViewModel,
         makeEntryForm: @escaping EntryFormFactory) {
        self.viewModel = viewModel
        self.makeEntryForm = makeEntryForm
        calendarController = MoodCalendarViewController(viewModel: calendarViewModel, makeEntryForm: makeEntryForm)
        super.init(nibName: nil, bundle: nil)
        title = "History"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit { Lifecycle.logDeinit(self) }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        buildTable()
        buildSearchAndFilter()
        buildStatusView()
        buildModeControl()
        subscription = viewModel.$state.sink { [weak self] state in self?.render(state) }
    }

    /// `true` while the calendar is shown instead of the list.
    var isShowingCalendar: Bool { modeControl.selectedSegmentIndex == 1 }

    private func buildModeControl() {
        modeControl.selectedSegmentIndex = 0
        modeControl.accessibilityIdentifier = "history.mode"
        modeControl.accessibilityLabel = "History view"
        modeControl.addAction(UIAction { [weak self] _ in self?.updateMode() }, for: .valueChanged)
        navigationItem.titleView = modeControl
    }

    /// Search and the tag filter belong to the list, so they leave the navigation bar with it.
    private func updateMode() {
        if isShowingCalendar {
            searchController.isActive = false
            navigationItem.searchController = nil
            navigationItem.rightBarButtonItem = nil
            if calendarController.parent == nil {
                addChild(calendarController)
                calendarController.view.translatesAutoresizingMaskIntoConstraints = false
                view.addSubview(calendarController.view)
                NSLayoutConstraint.activate([
                    calendarController.view.topAnchor.constraint(equalTo: view.topAnchor),
                    calendarController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                    calendarController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                    calendarController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
                ])
                calendarController.didMove(toParent: self)
            }
            calendarController.view.isHidden = false
            view.bringSubviewToFront(calendarController.view)
            // Hidden, not just covered, so VoiceOver can't reach the list behind the calendar.
            tableView.isHidden = true
            statusView.isHidden = true
        } else {
            calendarController.viewIfLoaded?.isHidden = true
            tableView.isHidden = false
            navigationItem.searchController = searchController
            navigationItem.rightBarButtonItem = filterButton
            render(viewModel.state)
        }
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // An error that arrived while another screen covered History is shown now.
        presentErrorIfNeeded(viewModel.state.deleteErrorMessage)
    }

    // MARK: - Building

    private func buildTable() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = Theme.background
        tableView.accessibilityIdentifier = "history.table"
        tableView.register(HistoryEntryCell.self, forCellReuseIdentifier: HistoryEntryCell.reuseIdentifier)
        tableView.delegate = self
        tableView.keyboardDismissMode = .onDrag
        dataSource.defaultRowAnimation = .fade
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func makeDataSource() -> HistoryDataSource {
        let dataSource = HistoryDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
            let cell = tableView.dequeueReusableCell(withIdentifier: HistoryEntryCell.reuseIdentifier, for: indexPath)
            if let cell = cell as? HistoryEntryCell, let entry = self?.entriesByID[id] {
                cell.configure(with: entry)
            }
            return cell
        }
        dataSource.titleForSection = { [weak self] start in self?.weekTitles[start] }
        return dataSource
    }

    private func buildSearchAndFilter() {
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        // Short, so it is not clipped at accessibility text sizes; the hint says what it searches.
        searchController.searchBar.placeholder = "Search"
        searchController.searchBar.searchTextField.accessibilityHint = "Finds entries by note, mood or tag."
        searchController.searchBar.searchTextField.accessibilityIdentifier = "history.search"
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        // The search bar is presented inside History, so the edit form can still open over it.
        definesPresentationContext = true

        filterButton.accessibilityIdentifier = "history.filter"
        filterButton.accessibilityLabel = "Filter by tag"
        navigationItem.rightBarButtonItem = filterButton
    }

    private func buildStatusView() {
        loadingIndicator.accessibilityLabel = "Loading history"
        loadingIndicator.accessibilityIdentifier = "history.loading"
        statusImage.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .largeTitle)
        statusImage.tintColor = Theme.secondaryText
        statusImage.contentMode = .scaleAspectFit
        statusImage.isAccessibilityElement = false
        statusTitle.font = .preferredFont(forTextStyle: .title3)
        statusTitle.adjustsFontForContentSizeCategory = true
        statusTitle.textAlignment = .center
        statusTitle.numberOfLines = 0
        statusTitle.accessibilityTraits.insert(.header)
        statusMessage.font = .preferredFont(forTextStyle: .body)
        statusMessage.adjustsFontForContentSizeCategory = true
        statusMessage.textColor = Theme.secondaryText
        statusMessage.textAlignment = .center
        statusMessage.numberOfLines = 0

        statusView.axis = .vertical
        statusView.alignment = .center
        statusView.spacing = 8
        statusView.translatesAutoresizingMaskIntoConstraints = false
        [loadingIndicator, statusImage, statusTitle, statusMessage, clearFiltersButton]
            .forEach(statusView.addArrangedSubview)
        statusView.setCustomSpacing(16, after: statusMessage)

        // Over the table, not its background view, so the Clear Filters button receives taps.
        // It is hidden whenever the list has rows, so it never blocks the table.
        view.addSubview(statusView)
        NSLayoutConstraint.activate([
            statusView.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            statusView.leadingAnchor.constraint(equalTo: view.readableContentGuide.leadingAnchor),
            statusView.trailingAnchor.constraint(equalTo: view.readableContentGuide.trailingAnchor)
        ])
    }

    private func makeClearFiltersButton() -> UIButton {
        var configuration = UIButton.Configuration.bordered()
        configuration.title = "Clear Filters"
        let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in
            self?.clearFilters()
        })
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.accessibilityIdentifier = "history.clearFilters"
        return button
    }

    private func clearFilters() {
        searchController.searchBar.text = ""
        viewModel.clearFilters()
    }

    // MARK: - Rendering

    private func render(_ state: HistoryState) {
        renderFilter(state.selectedTags)
        switch state.content {
        case .loading:
            showStatus(loading: true)
            apply([])
        case .empty:
            showStatus(symbol: "book.closed", title: "No entries yet",
                       message: "Moods you log on the Log tab appear here, grouped by week.", id: "history.empty")
            apply([])
        case .noMatches:
            showStatus(symbol: "magnifyingglass", title: "No matching entries",
                       message: Self.noMatchesMessage(query: state.searchQuery, tags: state.selectedTags),
                       id: "history.noMatches", showsClearFilters: true)
            apply([])
        case .readFailed(let message):
            showStatus(symbol: "exclamationmark.triangle", title: "History unavailable", message: message,
                       id: "history.error")
            apply([])
        case .weeks(let weeks):
            statusView.isHidden = true
            loadingIndicator.stopAnimating()
            apply(weeks)
        }
        if isShowingCalendar { statusView.isHidden = true }
        presentErrorIfNeeded(state.deleteErrorMessage)
    }

    /// Says what is filtering the list, so the user knows what to change.
    static func noMatchesMessage(query: String, tags: Set<MoodTag>) -> String {
        let tagNames = MoodTag.allCases.filter(tags.contains).map(\.title)
        let tagText = tagNames.count == 1
            ? "the tag \(tagNames[0])"
            : "all of the tags " + ListFormatter.localizedString(byJoining: tagNames)
        switch (query.isEmpty, tagNames.isEmpty) {
        case (false, true): return "No entries match “\(query)”. Try another word."
        case (true, false): return "No entries have \(tagText)."
        case (false, false): return "No entries with \(tagText) match “\(query)”."
        case (true, true): return "Try another word or another tag."
        }
    }

    private func showStatus(loading: Bool = false, symbol: String? = nil, title: String? = nil,
                            message: String? = nil, id: String? = nil, showsClearFilters: Bool = false) {
        statusView.isHidden = false
        clearFiltersButton.isHidden = !showsClearFilters
        loadingIndicator.isHidden = !loading
        if loading { loadingIndicator.startAnimating() } else { loadingIndicator.stopAnimating() }
        statusImage.image = symbol.flatMap { UIImage(systemName: $0) }
        statusImage.isHidden = symbol == nil
        statusTitle.text = title
        statusTitle.isHidden = title == nil
        statusTitle.accessibilityIdentifier = id
        statusMessage.text = message
        statusMessage.isHidden = message == nil
    }

    /// Turns weeks into a snapshot: sections are week starts, items are entry ids (ADR 001).
    private func apply(_ weeks: [HistoryWeek]) {
        var snapshot = NSDiffableDataSourceSnapshot<Date, MoodEntry.ID>()
        var entries: [MoodEntry.ID: MoodEntry] = [:]
        var titles: [Date: String] = [:]
        for week in weeks {
            snapshot.appendSections([week.start])
            snapshot.appendItems(week.entries.map(\.id), toSection: week.start)
            titles[week.start] = week.title
            week.entries.forEach { entries[$0.id] = $0 }
        }
        // Same id, new content (an edit): update the row in place instead of replacing it.
        let edited = entries.values.filter { entry in entriesByID[entry.id].map { $0 != entry } ?? false }
        snapshot.reconfigureItems(edited.map(\.id))
        // Same week, new title ("This week" becomes "Last week" after the day changes).
        let retitled = titles.filter { start, title in weekTitles[start].map { $0 != title } ?? false }.map(\.key)
        snapshot.reloadSections(retitled)

        entriesByID = entries
        weekTitles = titles
        let animate = hasAppliedSnapshot && view.window != nil && !UIAccessibility.isReduceMotionEnabled
        dataSource.apply(snapshot, animatingDifferences: animate)
        hasAppliedSnapshot = true
    }

    private func renderFilter(_ selected: Set<MoodTag>) {
        guard selected != renderedTags else { return }
        renderedTags = selected
        let tagActions = MoodTag.allCases.map { tag in
            // Stays open, so several tags can be picked in one go.
            UIAction(
                title: tag.title,
                image: UIImage(systemName: tag.symbolName),
                attributes: .keepsMenuPresented,
                state: selected.contains(tag) ? .on : .off
            ) { [weak self] _ in self?.viewModel.toggleTag(tag) }
        }
        let showAll = UIAction(
            title: "Show All",
            image: UIImage(systemName: "xmark.circle"),
            attributes: selected.isEmpty ? .disabled : []
        ) { [weak self] _ in self?.viewModel.clearTags() }
        filterButton.menu = UIMenu(
            // Tags narrow the list (ADR 002), so the menu says "all".
            title: "Show entries with all selected tags",
            children: [UIMenu(options: .displayInline, children: tagActions), showAll]
        )
        filterButton.image = UIImage(
            systemName: selected.isEmpty ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill"
        )
        let titles = MoodTag.allCases.filter(selected.contains).map(\.title)
        filterButton.accessibilityValue = titles.isEmpty ? "All entries" : titles.joined(separator: ", ")
    }

    // MARK: - Presenting

    /// The controller that can present now: History itself, or the active search controller.
    /// `nil` while the edit form or an alert is already on screen.
    private func availablePresenter() -> UIViewController? {
        var presenter: UIViewController = self
        while let presented = presenter.presentedViewController {
            guard presented === searchController else { return nil }
            presenter = presented
        }
        return presenter
    }

    private func openEditor(for entry: MoodEntry) {
        guard let presenter = availablePresenter() else { return }
        // The list refreshes through the repository's publisher, so dismissal needs no work here.
        presenter.present(makeEntryForm(.edit(entry), {}), animated: true)
    }

    private func presentErrorIfNeeded(_ message: String?) {
        guard let message, !isShowingError, viewIfLoaded?.window != nil,
              let presenter = availablePresenter() else { return }
        isShowingError = true
        let alert = UIAlertController(title: "Couldn't Delete", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.isShowingError = false
            self?.viewModel.dismissDeleteError()
        })
        presenter.present(alert, animated: true)
    }
}

// MARK: - Table delegate

extension HistoryViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let id = dataSource.itemIdentifier(for: indexPath), let entry = entriesByID[id] else { return }
        openEditor(for: entry)
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            // Reports the repository's real result: on failure the row slides back and the alert shows.
            guard let self else { return completion(false) }
            viewModel.delete(id, completion: completion)
        }
        delete.image = UIImage(systemName: "trash")
        let configuration = UISwipeActionsConfiguration(actions: [delete])
        // A long swipe while scrolling must not delete a journal entry: Delete needs its own tap.
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }
}

// MARK: - Search

extension HistoryViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        viewModel.setSearchText(searchController.searchBar.text ?? "")
    }
}

// MARK: - Data source

/// Adds week titles and swipe-to-delete to the diffable data source.
final class HistoryDataSource: UITableViewDiffableDataSource<Date, MoodEntry.ID> {
    var titleForSection: (Date) -> String? = { _ in nil }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sectionIdentifier(for: section).flatMap(titleForSection)
    }

    /// The diffable data source answers `false` by default, which would hide the swipe action.
    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        true
    }
}
