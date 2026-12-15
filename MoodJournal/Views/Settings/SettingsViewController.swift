import Combine
import UIKit

final class SettingsViewController: UITableViewController {
    private enum Row: Equatable {
        case reminder, time, openSettings, reminderError
        case demoData, deleteAll, journalMessage
    }

    private let viewModel: SettingsViewModel
    private let openURL: (URL) -> Void
    private weak var reminderSwitch: UISwitch?
    private weak var timePicker: UIDatePicker?
    private var state = SettingsState()
    private var subscriptions = Set<AnyCancellable>()

    init(viewModel: SettingsViewModel, openURL: @escaping (URL) -> Void) {
        self.viewModel = viewModel
        self.openURL = openURL
        super.init(style: .insetGrouped)
        title = "Settings"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit { Lifecycle.logDeinit(self) }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.rowHeight = UITableView.automaticDimension
        viewModel.$state.sink { [weak self] state in self?.render(state) }.store(in: &subscriptions)
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                guard let self, viewIfLoaded?.window != nil else { return }
                refreshReminder()
            }
            .store(in: &subscriptions)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshReminder()
    }

    private func refreshReminder() {
        Task { [viewModel] in await viewModel.refreshReminder() }
    }

    private var reminderRows: [Row] {
        var rows: [Row] = [.reminder]
        if state.reminderOn { rows.append(.time) }
        if state.authorization == .denied { rows.append(.openSettings) }
        if state.reminderError != nil { rows.append(.reminderError) }
        return rows
    }

    private var journalRows: [Row] {
        state.journalMessage == nil ? [.demoData, .deleteAll] : [.demoData, .deleteAll, .journalMessage]
    }

    private func render(_ nextState: SettingsState) {
        let oldReminderRows = reminderRows
        let oldState = state
        state = nextState
        reminderSwitch?.isOn = state.reminderOn
        reminderSwitch?.isEnabled = !state.isUpdatingReminder
        if let timePicker { configureTimePicker(timePicker) }
        if oldReminderRows != reminderRows || oldState.reminderError != state.reminderError {
            tableView.reloadSections(IndexSet(integer: 0), with: .none)
        }
        if oldState.isUpdatingJournal != state.isUpdatingJournal || oldState.journalMessage != state.journalMessage {
            tableView.reloadSections(IndexSet(integer: 1), with: .none)
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? reminderRows.count : journalRows.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Reminder" : "Journal"
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        section == 1 ? "Loading demo data replaces your journal with sample entries." : nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = row(at: indexPath)
        switch row {
        case .reminder:
            return reminderControlCell()
        case .time:
            return timeControlCell()
        case .openSettings:
            let cell = makeCell("Open Settings", id: "settings.openSettings", color: .systemBlue, action: true)
            var content = cell.contentConfiguration as? UIListContentConfiguration
            content?.secondaryText = "Notifications are off for Mood Journal."
            cell.contentConfiguration = content
            cell.accessibilityHint = "Notifications are off for Mood Journal."
            return cell
        case .reminderError:
            return makeCell(state.reminderError ?? "", id: "settings.reminder.error", color: .secondaryLabel)
        case .demoData:
            return journalActionCell("Load demo data", id: "settings.demoData", color: .systemBlue)
        case .deleteAll:
            return journalActionCell("Delete all data", id: "settings.deleteAll", color: .systemRed)
        case .journalMessage:
            return makeCell(state.journalMessage ?? "", id: "settings.journal.status", color: .secondaryLabel)
        }
    }

    private func reminderControlCell() -> UITableViewCell {
        let toggle = UISwitch()
        toggle.accessibilityLabel = "Daily reminder"
        toggle.accessibilityIdentifier = "settings.reminder.toggle"
        toggle.isOn = state.reminderOn
        toggle.isEnabled = !state.isUpdatingReminder
        toggle.addAction(UIAction { [weak self, weak toggle] _ in
            guard let self, let toggle else { return }
            let isOn = toggle.isOn
            Task { [viewModel] in await viewModel.setReminder(on: isOn) }
        }, for: .valueChanged)
        reminderSwitch = toggle
        return controlCell("Daily reminder", control: toggle)
    }

    private func timeControlCell() -> UITableViewCell {
        let picker = UIDatePicker()
        picker.datePickerMode = .time
        picker.preferredDatePickerStyle = .compact
        picker.minuteInterval = 5
        picker.accessibilityLabel = "Reminder time"
        picker.accessibilityIdentifier = "settings.reminder.time"
        configureTimePicker(picker)
        picker.addAction(UIAction { [weak self, weak picker] _ in
            guard let self, let picker else { return }
            let time = Calendar.current.dateComponents([.hour, .minute], from: picker.date)
            Task { [viewModel] in await viewModel.setReminderTime(time) }
        }, for: .valueChanged)
        timePicker = picker
        return controlCell("Time", control: picker)
    }

    private func configureTimePicker(_ picker: UIDatePicker) {
        picker.isEnabled = !state.isUpdatingReminder
        let calendar = Calendar.current
        let currentTime = calendar.dateComponents([.hour, .minute], from: picker.date)
        if state.reminderTime != currentTime,
           let hour = state.reminderTime.hour, let minute = state.reminderTime.minute,
           let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: .now) {
            picker.setDate(date, animated: false)
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch row(at: indexPath) {
        case .openSettings:
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
        case .demoData, .deleteAll:
            guard !state.isUpdatingJournal else { return }
            confirmJournalAction(replace: row(at: indexPath) == .demoData)
        default:
            break
        }
    }

    private func row(at indexPath: IndexPath) -> Row {
        (indexPath.section == 0 ? reminderRows : journalRows)[indexPath.row]
    }

    private func makeCell(_ title: String, id: String? = nil, color: UIColor = .label,
                          action: Bool = false) -> UITableViewCell {
        let cell = UITableViewCell()
        var content = cell.defaultContentConfiguration()
        content.text = title
        content.textProperties.color = color
        cell.contentConfiguration = content
        cell.selectionStyle = action ? .default : .none
        cell.accessibilityIdentifier = id
        if id != nil {
            cell.isAccessibilityElement = true
            cell.accessibilityLabel = title
            cell.accessibilityTraits.insert(action ? .button : .staticText)
        }
        return cell
    }

    private func controlCell(_ title: String, control: UIView) -> UITableViewCell {
        let cell = makeCell(title)
        control.sizeToFit()
        cell.accessoryView = control
        // Keep the standard control independently accessible with its own label.
        cell.isAccessibilityElement = false
        cell.accessibilityElements = [control]
        return cell
    }

    private func journalActionCell(_ title: String, id: String, color: UIColor) -> UITableViewCell {
        let busy = state.isUpdatingJournal
        let cell = makeCell(title, id: id, color: busy ? .secondaryLabel : color, action: !busy)
        cell.isUserInteractionEnabled = !busy
        if busy {
            let spinner = UIActivityIndicatorView(style: .medium)
            spinner.startAnimating()
            cell.accessoryView = spinner
            cell.accessibilityTraits.insert(.notEnabled)
        }
        return cell
    }

    private func confirmJournalAction(replace: Bool) {
        let alert = UIAlertController(
            title: replace ? "Replace all entries with demo data?" : "Delete all entries?",
            message: replace ? "Your existing entries will be replaced." : "This can’t be undone.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: replace ? "Replace All Entries" : "Delete All Entries",
                                      style: .destructive) { [weak self] _ in
            if replace {
                self?.viewModel.loadDemoData()
            } else {
                self?.viewModel.deleteAllData()
            }
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
}
