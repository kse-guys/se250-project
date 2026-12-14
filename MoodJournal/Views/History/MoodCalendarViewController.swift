import Combine
import UIKit

/// History's calendar mode (ADR 003): the month grid on top, the selected day's entries below.
/// Tapping an entry opens the same edit form as the list. Embedded by `HistoryViewController`.
final class MoodCalendarViewController: UIViewController {
    private let viewModel: MoodCalendarViewModel
    private let makeEntryForm: EntryFormFactory
    private var subscription: AnyCancellable?

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let calendarView: MoodCalendarView
    private let calendarCell = UITableViewCell()
    private let statusLabel = UILabel()
    private let dayTitle: Date.FormatStyle

    private var state = MoodCalendarState()

    init(viewModel: MoodCalendarViewModel, makeEntryForm: @escaping EntryFormFactory,
         calendar: Calendar = .autoupdatingCurrent) {
        self.viewModel = viewModel
        self.makeEntryForm = makeEntryForm
        calendarView = MoodCalendarView(calendar: calendar)
        dayTitle = Date.FormatStyle(locale: calendar.locale ?? .autoupdatingCurrent, calendar: calendar,
                                    timeZone: calendar.timeZone).weekday(.wide).day().month(.wide)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit { Lifecycle.logDeinit(self) }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        view.accessibilityIdentifier = "history.calendar"

        calendarView.onPreviousMonth = { [weak self] in self?.viewModel.showPreviousMonth() }
        calendarView.onNextMonth = { [weak self] in self?.viewModel.showNextMonth() }
        calendarView.onSelectDay = { [weak self] day in self?.viewModel.select(day) }
        calendarView.translatesAutoresizingMaskIntoConstraints = false
        calendarCell.backgroundColor = .clear
        calendarCell.backgroundConfiguration = .clear()
        calendarCell.selectionStyle = .none
        calendarCell.contentView.addSubview(calendarView)
        NSLayoutConstraint.activate([
            calendarView.topAnchor.constraint(equalTo: calendarCell.contentView.topAnchor),
            calendarView.leadingAnchor.constraint(equalTo: calendarCell.contentView.leadingAnchor),
            calendarView.trailingAnchor.constraint(equalTo: calendarCell.contentView.trailingAnchor),
            calendarView.bottomAnchor.constraint(equalTo: calendarCell.contentView.bottomAnchor)
        ])

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = Theme.background
        tableView.register(HistoryEntryCell.self, forCellReuseIdentifier: HistoryEntryCell.reuseIdentifier)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.accessibilityIdentifier = "history.calendar.table"
        view.addSubview(tableView)

        statusLabel.font = .preferredFont(forTextStyle: .body)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = Theme.secondaryText
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: view.readableContentGuide.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: view.readableContentGuide.trailingAnchor)
        ])

        subscription = viewModel.$state.sink { [weak self] state in self?.render(state) }
    }

    private func render(_ state: MoodCalendarState) {
        self.state = state
        switch state.content {
        case .loading:
            statusLabel.text = "Loading…"
            statusLabel.accessibilityIdentifier = "history.calendar.loading"
            statusLabel.isHidden = false
            tableView.isHidden = true
        case .readFailed(let message):
            statusLabel.text = message
            statusLabel.accessibilityIdentifier = "history.calendar.error"
            statusLabel.isHidden = false
            tableView.isHidden = true
        case .month(let month):
            statusLabel.isHidden = true
            tableView.isHidden = false
            calendarView.render(month, selectedDay: state.selectedDay, canShowNextMonth: state.canShowNextMonth)
        }
        tableView.reloadData()
    }

    private func openEditor(for entry: MoodEntry) {
        // Presented by History (the parent), like the list's edit form, and only once at a time.
        let host = parent ?? self
        guard host.presentedViewController == nil else { return }
        host.present(makeEntryForm(.edit(entry), {}), animated: true)
    }
}

// MARK: - Table

extension MoodCalendarViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        state.selectedDay == nil ? 1 : 2
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? 1 : state.selectedEntries.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 0 { return calendarCell }
        let cell = tableView.dequeueReusableCell(withIdentifier: HistoryEntryCell.reuseIdentifier, for: indexPath)
        (cell as? HistoryEntryCell)?.configure(with: state.selectedEntries[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard section == 1, let day = state.selectedDay else { return nil }
        return day.formatted(dayTitle)
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch section {
        case 0: state.selectedDay == nil ? "Tap a day to see its entries." : nil
        default: state.selectedEntries.isEmpty ? "No moods logged on this day." : nil
        }
    }

    func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        indexPath.section == 1
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == 1, state.selectedEntries.indices.contains(indexPath.row) else { return }
        openEditor(for: state.selectedEntries[indexPath.row])
    }
}
