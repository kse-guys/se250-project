import Combine
import Foundation

struct SettingsState: Equatable {
    var reminderOn = false
    var reminderTime = DateComponents(hour: 20, minute: 0)
    var authorization: ReminderAuthorization = .notDetermined
    var isUpdatingReminder = false
    var reminderError: String?
    var isUpdatingJournal = false
    var journalMessage: String?
}

final class SettingsViewModel {
    @Published private(set) var state = SettingsState()

    private let repository: MoodRepository
    private let scheduler: NotificationScheduler
    private let demoEntries: () -> [MoodEntry]
    private var journalAction: AnyCancellable?

    init(repository: MoodRepository, scheduler: NotificationScheduler, demoEntries: @escaping () -> [MoodEntry]) {
        self.repository = repository
        self.scheduler = scheduler
        self.demoEntries = demoEntries
    }

    deinit { Lifecycle.logDeinit(self) }

    func refreshReminder() async {
        guard !state.isUpdatingReminder else { return }
        state.isUpdatingReminder = true
        await readReminder()
        state.isUpdatingReminder = false
    }

    func setReminder(on: Bool) async {
        guard !state.isUpdatingReminder else { return }
        state.isUpdatingReminder = true
        state.reminderError = nil
        defer { state.isUpdatingReminder = false }

        if !on {
            scheduler.cancelDailyReminder()
            state.reminderOn = false
            return
        }

        do {
            state.authorization = await scheduler.authorizationStatus()
            if state.authorization == .notDetermined {
                let granted = try await scheduler.requestAuthorization()
                state.authorization = granted ? .allowed : .denied
            }
            guard state.authorization == .allowed else {
                state.reminderOn = false
                return
            }
            try await scheduler.scheduleDailyReminder(at: state.reminderTime)
            state.reminderOn = true
        } catch {
            await readReminder()
            state.reminderError = "Couldn’t turn on the daily reminder. Please try again."
        }
    }

    func setReminderTime(_ time: DateComponents) async {
        guard state.reminderOn, !state.isUpdatingReminder, time != state.reminderTime else { return }
        state.isUpdatingReminder = true
        state.reminderError = nil
        defer { state.isUpdatingReminder = false }

        do {
            try await scheduler.scheduleDailyReminder(at: time)
            state.reminderTime = time
        } catch {
            await readReminder()
            state.reminderError = "Couldn’t change the reminder time. Please try again."
        }
    }

    private func readReminder() async {
        let authorization = await scheduler.authorizationStatus()
        let time = await scheduler.currentReminder()
        state.authorization = authorization
        state.reminderOn = authorization == .allowed && time != nil
        if let time { state.reminderTime = time }
    }

    func loadDemoData() {
        guard !state.isUpdatingJournal else { return }
        let entries = demoEntries()
        let message = entries.count == 1 ? "Loaded 1 demo entry." : "Loaded \(entries.count) demo entries."
        updateJournal(successMessage: message) {
            repository.replaceAll(with: entries)
        }
    }

    func deleteAllData() {
        guard !state.isUpdatingJournal else { return }
        updateJournal(successMessage: "All entries deleted.") { repository.deleteAll() }
    }

    private func updateJournal(
        successMessage: String, action: () -> AnyPublisher<Void, RepositoryError>
    ) {
        state.isUpdatingJournal = true
        state.journalMessage = nil
        journalAction = action().sink { [weak self] result in
            guard let self else { return }
            switch result {
            case .finished: state.journalMessage = successMessage
            case .failure(let error): state.journalMessage = error.localizedDescription
            }
            state.isUpdatingJournal = false
        } receiveValue: { _ in }
    }
}
