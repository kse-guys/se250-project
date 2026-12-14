import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class MoodCalendarTests: XCTestCase {
    /// Monday first, UTC, English names. The reference date is Tuesday 2026-12-01, 12:00 UTC.
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    private var calendar: Calendar { Self.calendar }
    private let now = Fixtures.referenceDate

    private func month(_ entries: [MoodEntry], containing date: Date? = nil, calendar: Calendar? = nil) -> MoodCalendarMonth {
        MoodCalendar.month(containing: date ?? now, entries: entries, calendar: calendar ?? self.calendar, now: now)
    }

    // MARK: - Layout

    func testMonthHasEveryDayAndStartsUnderItsWeekday() {
        let december = month([])

        XCTAssertEqual(december.title, "December 2026")
        XCTAssertEqual(december.days.count, 31)
        XCTAssertEqual(december.days.first?.day, 1)
        XCTAssertEqual(december.weekdaySymbols, ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
        XCTAssertEqual(december.leadingBlankDays, 1, "1 December 2026 is a Tuesday")
    }

    func testFirstWeekdayChangesTheColumns() {
        var sundayFirst = calendar
        sundayFirst.firstWeekday = 1

        let december = month([], calendar: sundayFirst)

        XCTAssertEqual(december.weekdaySymbols.first, "Sun")
        XCTAssertEqual(december.leadingBlankDays, 2)
    }

    func testTodayAndFutureDaysAreMarked() {
        let december = month([])

        XCTAssertEqual(december.days.filter(\.isToday).map(\.day), [1])
        XCTAssertFalse(december.days[0].isFuture)
        XCTAssertTrue(december.days[1].isFuture)
    }

    // MARK: - Moods

    func testDailyAverageCountsEveryEntryOfTheDayAndRoundsToAFace() {
        let entries = [
            Fixtures.entry(mood: .great),
            Fixtures.entry(mood: .okay),
            Fixtures.entry(mood: .okay)
        ]

        let today = month(entries).days[0]

        XCTAssertEqual(today.entryCount, 3)
        XCTAssertEqual(today.averageMood ?? 0, 11.0 / 3, accuracy: 0.0001)
        XCTAssertEqual(today.mood, .good)
    }

    func testEntriesOfOtherMonthsAreLeftOut() {
        let november = month([Fixtures.entry(daysAgo: 1, mood: .bad)], containing: now)

        XCTAssertEqual(november.loggedDayCount, 0)
        XCTAssertNil(november.averageMood)

        let previous = month([Fixtures.entry(daysAgo: 1, mood: .bad)], containing: now.addingTimeInterval(-86_400))
        XCTAssertEqual(previous.title, "November 2026")
        XCTAssertEqual(previous.days[29].mood, .bad)
        XCTAssertEqual(previous.loggedDayCount, 1)
    }

    func testMonthAverageGivesEveryLoggedDayTheSameWeight() {
        let november = month([
            Fixtures.entry(daysAgo: 1, mood: .great),
            Fixtures.entry(daysAgo: 1, mood: .great),
            Fixtures.entry(daysAgo: 1, mood: .great),
            Fixtures.entry(daysAgo: 2, mood: .awful)
        ], containing: now.addingTimeInterval(-86_400))

        XCTAssertEqual(november.loggedDayCount, 2)
        XCTAssertEqual(november.averageMood, 3)
    }

    // MARK: - View model

    private let dayChanges = PassthroughSubject<Void, Never>()
    private var clock = Fixtures.referenceDate

    private func makeViewModel(_ repository: MockMoodRepository) -> MoodCalendarViewModel {
        MoodCalendarViewModel(
            repository: repository,
            calendar: calendar,
            now: { [unowned self] in clock },
            dayChanges: dayChanges.eraseToAnyPublisher()
        )
    }

    private func shownMonth(_ viewModel: MoodCalendarViewModel, file: StaticString = #filePath, line: UInt = #line) -> MoodCalendarMonth? {
        guard case .month(let month) = viewModel.state.content else {
            XCTFail("Expected a month, got \(viewModel.state.content)", file: file, line: line)
            return nil
        }
        return month
    }

    func testLoadingThenTheCurrentMonthWithTodaySelected() {
        let entry = Fixtures.entry(mood: .good)
        let repository = MockMoodRepository(entries: [entry, Fixtures.entry(daysAgo: 1)], emitsImmediately: false)
        let viewModel = makeViewModel(repository)
        XCTAssertEqual(viewModel.state.content, .loading)

        repository.finishLoading()

        XCTAssertEqual(shownMonth(viewModel)?.title, "December 2026")
        XCTAssertEqual(viewModel.state.selectedDay, calendar.startOfDay(for: clock))
        XCTAssertEqual(viewModel.state.selectedEntries, [entry])
        XCTAssertFalse(viewModel.state.canShowNextMonth)
    }

    func testFailedReadShowsTheRepositoryMessage() {
        let viewModel = makeViewModel(MockMoodRepository(loadOutcome: .readFailed("disk error")))

        XCTAssertEqual(viewModel.state.content, .readFailed(RepositoryError.readFailed("disk error").localizedDescription))
    }

    func testMonthNavigationStopsAtTheCurrentMonth() {
        let viewModel = makeViewModel(MockMoodRepository())

        viewModel.showNextMonth()
        XCTAssertEqual(shownMonth(viewModel)?.title, "December 2026")

        viewModel.showPreviousMonth()
        XCTAssertEqual(shownMonth(viewModel)?.title, "November 2026")
        XCTAssertTrue(viewModel.state.canShowNextMonth)
        XCTAssertNil(viewModel.state.selectedDay, "Only the current month preselects a day")

        viewModel.showNextMonth()
        XCTAssertEqual(shownMonth(viewModel)?.title, "December 2026")
        XCTAssertFalse(viewModel.state.canShowNextMonth)
    }

    func testSelectingADayShowsItsEntriesNewestFirstAndFutureDaysAreIgnored() {
        let morning = Fixtures.entry(daysAgo: 1.2, mood: .bad)
        let evening = Fixtures.entry(daysAgo: 1, mood: .great)
        let viewModel = makeViewModel(MockMoodRepository(entries: [morning, evening]))
        viewModel.showPreviousMonth()
        let november30 = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: clock))!

        viewModel.select(november30.addingTimeInterval(3_600))
        XCTAssertEqual(viewModel.state.selectedDay, november30)
        XCTAssertEqual(viewModel.state.selectedEntries, [evening, morning])

        viewModel.showNextMonth()
        viewModel.select(calendar.date(byAdding: .day, value: 3, to: clock)!)
        XCTAssertEqual(viewModel.state.selectedDay, calendar.startOfDay(for: clock), "Still today")
    }

    func testEditsAndNewMonthsRefreshTheCalendar() {
        let repository = MockMoodRepository()
        repository.echoesWrites = true
        let viewModel = makeViewModel(repository)
        var entry = Fixtures.entry(mood: .good)

        _ = repository.add(entry)
        XCTAssertEqual(shownMonth(viewModel)?.days[0].mood, .good)

        entry.mood = .awful
        _ = repository.update(entry)
        XCTAssertEqual(shownMonth(viewModel)?.days[0].mood, .awful)
        XCTAssertEqual(viewModel.state.selectedEntries.first?.mood, .awful)

        // A month later the current month moves along with the clock.
        clock = calendar.date(byAdding: .month, value: 1, to: clock)!
        dayChanges.send()
        XCTAssertEqual(shownMonth(viewModel)?.title, "January 2027")
    }

    func testViewModelIsDeallocated() {
        let repository = MockMoodRepository(entries: [Fixtures.entry()])
        assertDeallocated({ self.makeViewModel(repository) }) { viewModel in
            viewModel.showPreviousMonth()
            viewModel.select(Fixtures.referenceDate.addingTimeInterval(-86_400))
            repository.send([])
            self.dayChanges.send()
        }
    }
}
