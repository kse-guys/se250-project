import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class TodayViewModelTests: XCTestCase {
    private var repository: MockMoodRepository!
    private var dayChanges: PassthroughSubject<Void, Never>!
    private var calendar: Calendar!
    private var updates: [JarUpdate]!
    private var cancellables: Set<AnyCancellable>!
    /// The view model's clock. Tests move it forward to cross midnight.
    private var now: Date!
    private var sut: TodayViewModel!

    override func setUpWithError() throws {
        now = Fixtures.referenceDate
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        calendar = utc
        dayChanges = PassthroughSubject<Void, Never>()
        updates = []
        cancellables = []
    }

    private func makeSUT(
        entries: [MoodEntry] = [],
        loadOutcome: LoadOutcome? = nil,
        emitsImmediately: Bool = true,
        echoesWrites: Bool = false
    ) {
        repository = MockMoodRepository(entries: entries, loadOutcome: loadOutcome, emitsImmediately: emitsImmediately)
        repository.echoesWrites = echoesWrites
        sut = TodayViewModel(
            repository: repository,
            calendar: calendar,
            now: { [weak self] in self?.now ?? Fixtures.referenceDate },
            dayChanges: dayChanges.eraseToAnyPublisher()
        )
        sut.jarUpdates.sink { [weak self] in self?.updates.append($0) }.store(in: &cancellables)
    }

    private func entry(hour: Int, minute: Int = 0, dayOffset: Int = 0, mood: MoodLevel = .good) -> MoodEntry {
        // referenceDate is 2026-12-01 12:00 UTC.
        let day = calendar.startOfDay(for: Fixtures.referenceDate)
        var parts = DateComponents()
        parts.day = dayOffset
        parts.hour = hour
        parts.minute = minute
        let date = calendar.date(byAdding: parts, to: day)!
        return MoodEntry(date: date, mood: mood)
    }

    func testStartsLoadingAndCannotLog() {
        makeSUT(emitsImmediately: false)
        XCTAssertEqual(sut.state.phase, .loading)
        XCTAssertFalse(sut.state.canLog)
    }

    func testReadyAfterRepositoryEmits() {
        makeSUT(emitsImmediately: false)
        repository.finishLoading()
        XCTAssertEqual(sut.state.phase, .ready)
        XCTAssertTrue(sut.state.canLog)
    }

    func testOnlyTodaysEntriesBecomeBalls() {
        let today = entry(hour: 9)
        let yesterday = entry(hour: 9, dayOffset: -1)
        makeSUT(entries: [today, yesterday])
        XCTAssertEqual(sut.state.balls.map(\.id), [today.id])
    }

    func testEntryAtMidnightBoundary() {
        let lateYesterday = entry(hour: 23, minute: 59, dayOffset: -1)
        let earlyToday = entry(hour: 0, minute: 1)
        makeSUT(entries: [lateYesterday, earlyToday])
        XCTAssertEqual(sut.state.balls.map(\.id), [earlyToday.id])
    }

    func testBallsAreOldestFirst() {
        let morning = entry(hour: 8)
        let noon = entry(hour: 11)
        let evening = entry(hour: 18)
        makeSUT(entries: [evening, morning, noon])
        XCTAssertEqual(sut.state.balls.map(\.id), [morning.id, noon.id, evening.id])
    }

    func testCapKeepsNewest24AndCountsHidden() {
        let entries = (0..<30).map { entry(hour: 0, minute: $0) }
        makeSUT(entries: entries)
        XCTAssertEqual(sut.state.balls.count, 24)
        XCTAssertEqual(sut.state.hiddenCount, 6)
        XCTAssertEqual(sut.state.balls.first?.id, entries[6].id)
        XCTAssertEqual(sut.state.balls.last?.id, entries[29].id)
    }

    func testLatestIsNewestToday() {
        let morning = entry(hour: 8)
        let evening = entry(hour: 18)
        makeSUT(entries: [morning, evening, entry(hour: 9, dayOffset: -1)])
        XCTAssertEqual(sut.state.latest?.id, evening.id)
    }

    func testReadFailedDisablesLogging() {
        makeSUT(loadOutcome: .readFailed("boom"))
        XCTAssertEqual(
            sut.state.phase,
            .readFailed(message: RepositoryError.readFailed("boom").errorDescription!)
        )
        XCTAssertFalse(sut.state.canLog)
    }

    func testRecoveredFromCorruptFileShowsNotice() {
        makeSUT(loadOutcome: .recoveredFromCorruptFile(backup: URL(fileURLWithPath: "/tmp/backup.json")))

        XCTAssertEqual(
            sut.state.notice,
            "Your journal couldn't be read, so it was moved to a backup and a new one was started."
        )
        XCTAssertTrue(sut.state.canLog, "a recovered journal is usable")
    }

    func testNoNoticeAfterNormalLoad() {
        makeSUT(entries: [entry(hour: 9)])
        XCTAssertNil(sut.state.notice)
    }

    func testNoNoticeAfterReadFailure() {
        makeSUT(loadOutcome: .readFailed("boom"))
        XCTAssertNil(sut.state.notice, "a failed read shows the error, not the recovery notice")
    }

    func testDismissNoticeClearsItForGood() {
        makeSUT(loadOutcome: .recoveredFromCorruptFile(backup: URL(fileURLWithPath: "/tmp/backup.json")))

        sut.dismissNotice()
        repository.send([entry(hour: 10)])

        XCTAssertNil(sut.state.notice, "the notice is shown once")
    }

    func testFirstVisibleEmitsInitialUpdate() {
        makeSUT(entries: [entry(hour: 9)])
        XCTAssertTrue(updates.isEmpty)
        sut.setJarVisible(true)
        XCTAssertEqual(updates.count, 1)
        XCTAssertTrue(updates[0].isInitial)
    }

    func testInsertWhileVisibleEmitsDrop() {
        makeSUT(echoesWrites: true)
        sut.setJarVisible(true)
        updates.removeAll()
        _ = awaitCompletion(repository.add(entry(hour: 10)))
        XCTAssertEqual(updates.count, 1)
        XCTAssertEqual(updates[0].inserted.count, 1)
        XCTAssertFalse(updates[0].isInitial)
    }

    func testUpdatesAreBufferedWhileHiddenAndMergedOnVisible() {
        makeSUT(echoesWrites: true)
        sut.setJarVisible(true)
        sut.setJarVisible(false)
        updates.removeAll()
        _ = awaitCompletion(repository.add(entry(hour: 10)))
        _ = awaitCompletion(repository.add(entry(hour: 11)))
        XCTAssertTrue(updates.isEmpty)
        XCTAssertEqual(sut.state.balls.count, 2)
        sut.setJarVisible(true)
        XCTAssertEqual(updates.count, 1)
        XCTAssertEqual(updates[0].inserted.count, 2)
    }

    func testInsertThenDeleteWhileHiddenEmitsNothing() {
        // A ball is already in the jar: removing the last ball would be an initial re-place (JarDiff).
        makeSUT(entries: [entry(hour: 8)], echoesWrites: true)
        sut.setJarVisible(true)
        sut.setJarVisible(false)
        updates.removeAll()
        let added = entry(hour: 10)
        _ = awaitCompletion(repository.add(added))
        _ = awaitCompletion(repository.delete(id: added.id))
        sut.setJarVisible(true)
        XCTAssertTrue(updates.isEmpty)
    }

    func testDayChangeEmitsInitial() {
        makeSUT(entries: [entry(hour: 9), entry(hour: 11)])
        sut.setJarVisible(true)
        updates.removeAll()
        XCTAssertEqual(sut.state.balls.count, 2)

        now = now.addingTimeInterval(24 * 60 * 60)   // midnight has passed
        dayChanges.send()

        XCTAssertTrue(sut.state.balls.isEmpty, "yesterday's balls leave the jar")
        XCTAssertNil(sut.state.latest)
        XCTAssertEqual(updates.count, 1)
        XCTAssertTrue(updates[0].isInitial)
    }

    func testViewModelIsDeallocated() {
        assertDeallocated({
            TodayViewModel(
                repository: MockMoodRepository(entries: [entry(hour: 9)]),
                calendar: calendar,
                now: { Fixtures.referenceDate },
                dayChanges: dayChanges.eraseToAnyPublisher()
            )
        }) { viewModel in
            viewModel.setJarVisible(true)
            self.dayChanges.send()
        }
    }
}
