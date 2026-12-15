import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class SettingsViewModelTests: XCTestCase {
    private final class Scheduler: NotificationScheduler {
        var authorization: ReminderAuthorization = .notDetermined
        var granted = true
        var time: DateComponents?
        var failsToSchedule = false
        var requests = 0

        func authorizationStatus() async -> ReminderAuthorization { authorization }
        func requestAuthorization() async throws -> Bool {
            requests += 1
            authorization = granted ? .allowed : .denied
            return granted
        }
        func currentReminder() async -> DateComponents? { time }
        func scheduleDailyReminder(at time: DateComponents) async throws {
            if failsToSchedule { throw CocoaError(.fileWriteUnknown) }
            self.time = time
        }
        func cancelDailyReminder() { time = nil }
    }

    func testEnablingRequestsPermissionThenSchedulesAndReschedulesOneReminder() async {
        let scheduler = Scheduler()
        let viewModel = SettingsViewModel(repository: MockMoodRepository(), scheduler: scheduler, demoEntries: { [] })

        await viewModel.refreshReminder()
        XCTAssertEqual(scheduler.requests, 0)
        await viewModel.setReminder(on: true)
        XCTAssertEqual(scheduler.requests, 1)
        XCTAssertEqual(scheduler.time, DateComponents(hour: 20, minute: 0))
        XCTAssertTrue(viewModel.state.reminderOn)

        let newTime = DateComponents(hour: 8, minute: 35)
        await viewModel.setReminderTime(newTime)
        XCTAssertEqual(scheduler.time, newTime)

        await viewModel.setReminder(on: false)
        XCTAssertNil(scheduler.time)
        XCTAssertFalse(viewModel.state.reminderOn)
    }

    func testDeniedPermissionKeepsReminderOffWithoutRepeatingPrompt() async {
        let scheduler = Scheduler()
        scheduler.granted = false
        let viewModel = SettingsViewModel(repository: MockMoodRepository(), scheduler: scheduler, demoEntries: { [] })

        await viewModel.setReminder(on: true)
        await viewModel.setReminder(on: true)
        XCTAssertEqual(scheduler.requests, 1)
        XCTAssertEqual(viewModel.state.authorization, .denied)
        XCTAssertFalse(viewModel.state.reminderOn)
        XCTAssertNil(scheduler.time)
    }

    func testRefreshReadsExistingReminderAndDetectsRevokedPermission() async {
        let scheduler = Scheduler()
        scheduler.authorization = .allowed
        scheduler.time = DateComponents(hour: 9, minute: 30)
        let viewModel = SettingsViewModel(repository: MockMoodRepository(), scheduler: scheduler, demoEntries: { [] })

        await viewModel.refreshReminder()
        XCTAssertTrue(viewModel.state.reminderOn)
        XCTAssertEqual(viewModel.state.reminderTime, scheduler.time)
        scheduler.authorization = .denied
        await viewModel.refreshReminder()
        XCTAssertFalse(viewModel.state.reminderOn)
        XCTAssertEqual(viewModel.state.authorization, .denied)
    }

    func testFailedRescheduleKeepsTheExistingTimeAndShowsAnError() async {
        let scheduler = Scheduler()
        scheduler.authorization = .allowed
        scheduler.time = DateComponents(hour: 9, minute: 30)
        scheduler.failsToSchedule = true
        let viewModel = SettingsViewModel(repository: MockMoodRepository(), scheduler: scheduler, demoEntries: { [] })

        await viewModel.refreshReminder()
        await viewModel.setReminderTime(DateComponents(hour: 8, minute: 0))
        XCTAssertEqual(viewModel.state.reminderTime, scheduler.time)
        XCTAssertTrue(viewModel.state.reminderOn)
        XCTAssertNotNil(viewModel.state.reminderError)
    }

    func testRunningDemoReplacementIgnoresSecondAction() {
        let original = Fixtures.entry()
        let demo = Fixtures.entry()
        let repository = InMemoryMoodRepository(entries: [original])
        let viewModel = SettingsViewModel(repository: repository, scheduler: Scheduler(), demoEntries: { [demo] })

        viewModel.loadDemoData()
        XCTAssertTrue(viewModel.state.isUpdatingJournal)
        viewModel.deleteAllData()

        XCTAssertNotNil(awaitValue(viewModel.$state.eraseToAnyPublisher()) { !$0.isUpdatingJournal })
        XCTAssertEqual(viewModel.state.journalMessage, "Loaded 1 demo entry.")
        XCTAssertEqual(awaitValue(repository.entriesPublisher), [demo])
    }

    func testFailedReplacementReportsTheErrorAndReenablesActions() {
        let repository = MockMoodRepository()
        let error = RepositoryError.writeFailed("disk full")
        repository.nextResult = .failure(error)
        let viewModel = SettingsViewModel(repository: repository, scheduler: Scheduler(), demoEntries: { [] })

        viewModel.loadDemoData()

        XCTAssertEqual(viewModel.state.journalMessage, error.localizedDescription)
        XCTAssertFalse(viewModel.state.isUpdatingJournal)
        XCTAssertEqual(repository.deleteAllCount, 0)
    }

    func testViewModelIsDeallocatedAfterAJournalAction() {
        let repository = MockMoodRepository()
        let scheduler = Scheduler()
        assertDeallocated({
            SettingsViewModel(repository: repository, scheduler: scheduler, demoEntries: { [] })
        }) { $0.deleteAllData() }
    }
}
