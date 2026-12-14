import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class HistoryViewModelTests: XCTestCase {
    private let dayChanges = PassthroughSubject<Void, Never>()
    private var now = Fixtures.referenceDate   // Tuesday 2026-12-01, 12:00 UTC
    /// Weeks start on Monday, in UTC, with English month names, so titles are predictable.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    /// No debounce by default, so the search rules are checked synchronously.
    private func makeViewModel(
        _ repository: MockMoodRepository,
        searchDebounce: HistoryViewModel.SearchDebounce = { $0 }
    ) -> HistoryViewModel {
        HistoryViewModel(
            repository: repository,
            calendar: calendar,
            now: { [unowned self] in now },
            dayChanges: dayChanges.eraseToAnyPublisher(),
            searchDebounce: searchDebounce
        )
    }

    private func weeks(_ viewModel: HistoryViewModel, file: StaticString = #filePath, line: UInt = #line) -> [HistoryWeek] {
        guard case .weeks(let weeks) = viewModel.state.content else {
            XCTFail("Expected weeks, got \(viewModel.state.content)", file: file, line: line)
            return []
        }
        return weeks
    }

    // MARK: - Loading, empty and errors

    func testStaysLoadingUntilTheStoreIsReadThenShowsEmpty() {
        let repository = MockMoodRepository(emitsImmediately: false)
        let viewModel = makeViewModel(repository)
        XCTAssertEqual(viewModel.state.content, .loading)

        repository.finishLoading()

        XCTAssertEqual(viewModel.state.content, .empty)
    }

    func testFailedReadShowsTheRepositoryMessageInsteadOfTheEmptyState() {
        let viewModel = makeViewModel(MockMoodRepository(loadOutcome: .readFailed("disk error")))

        XCTAssertEqual(
            viewModel.state.content,
            .readFailed(RepositoryError.readFailed("disk error").localizedDescription)
        )
    }

    // MARK: - Grouping by week

    func testEntriesAreGroupedByWeekNewestFirstWithRelativeTitles() {
        let today = Fixtures.entry(daysAgo: 0)                 // Tue Dec 1
        let monday = Fixtures.entry(daysAgo: 1)                // Mon Nov 30, same week
        let sunday = Fixtures.entry(daysAgo: 2)                // Sun Nov 29, last week
        let older = Fixtures.entry(daysAgo: 16)                // Sun Nov 15, week of Nov 9
        let viewModel = makeViewModel(MockMoodRepository(entries: [older, sunday, today, monday]))

        let result = weeks(viewModel)

        // DateIntervalFormatter uses thin spaces around the dash.
        XCTAssertEqual(result.map { $0.title.replacingOccurrences(of: "\u{2009}", with: " ") },
                       ["This week", "Last week", "Nov 9 – 15"])
        XCTAssertEqual(result.map { $0.entries.map(\.id) }, [[today.id, monday.id], [sunday.id], [older.id]])
        XCTAssertEqual(result.first?.start, calendar.dateInterval(of: .weekOfYear, for: now)?.start)
    }

    func testFirstWeekdayFollowsTheCalendar() {
        var sundayFirst = calendar
        sundayFirst.firstWeekday = 1
        let viewModel = HistoryViewModel(
            repository: MockMoodRepository(entries: [Fixtures.entry(daysAgo: 0), Fixtures.entry(daysAgo: 2)]),
            calendar: sundayFirst,
            now: { Fixtures.referenceDate },
            dayChanges: Empty().eraseToAnyPublisher(),
            searchDebounce: { $0 }
        )

        // With Sunday as the first day, Sunday Nov 29 and Tuesday Dec 1 are the same week.
        XCTAssertEqual(weeks(viewModel).map(\.title), ["This week"])
    }

    func testWeeksInAnotherYearShowTheYear() {
        let viewModel = makeViewModel(MockMoodRepository(entries: [Fixtures.entry(daysAgo: 360)]))

        XCTAssertEqual(weeks(viewModel).first?.title.contains("2025"), true)
    }

    func testDayChangeRefreshesTheWeekTitles() {
        let viewModel = makeViewModel(MockMoodRepository(entries: [Fixtures.entry(daysAgo: 0)]))
        XCTAssertEqual(weeks(viewModel).map(\.title), ["This week"])

        now = calendar.date(byAdding: .day, value: 7, to: now)!
        dayChanges.send()

        XCTAssertEqual(weeks(viewModel).map(\.title), ["Last week"])
    }

    func testRepositoryChangesUpdateTheList() {
        let repository = MockMoodRepository()
        repository.echoesWrites = true
        let viewModel = makeViewModel(repository)
        var entry = Fixtures.entry(mood: .good)

        _ = repository.add(entry)
        XCTAssertEqual(weeks(viewModel).first?.entries, [entry])

        entry.mood = .bad
        _ = repository.update(entry)
        XCTAssertEqual(weeks(viewModel).first?.entries.first?.mood, .bad)

        _ = repository.delete(id: entry.id)
        XCTAssertEqual(viewModel.state.content, .empty)
    }

    // MARK: - Search

    func testSearchMatchesNoteMoodAndTagIgnoringCaseAndDiacritics() {
        let run = Fixtures.entry(mood: .great, tags: [.sport], note: "Morning run")
        let cafe = Fixtures.entry(daysAgo: 1, mood: .okay, tags: [.friends], note: "Café with Ola")
        let viewModel = makeViewModel(MockMoodRepository(entries: [run, cafe]))

        viewModel.setSearchText("cafe")
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [cafe])

        viewModel.setSearchText("GREAT")
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [run])

        viewModel.setSearchText("  friends ")
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [cafe])

        viewModel.setSearchText("great run")
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [run])

        viewModel.setSearchText("")
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [run, cafe])
    }

    func testNoMatchesIsDistinctFromAnEmptyJournal() {
        let viewModel = makeViewModel(MockMoodRepository(entries: [Fixtures.entry(note: "Quiet day")]))

        viewModel.setSearchText("exam")

        XCTAssertEqual(viewModel.state.content, .noMatches)
    }

    func testSearchWaitsForTheDebounceAndUsesOnlyTheLastText() {
        let first = Fixtures.entry(note: "Long day at work")
        let second = Fixtures.entry(daysAgo: 1, note: "Coffee with friends")
        let viewModel = makeViewModel(
            MockMoodRepository(entries: [first, second]),
            searchDebounce: HistoryViewModel.debounceOnMain
        )

        viewModel.setSearchText("l")
        viewModel.setSearchText("lo")
        viewModel.setSearchText("coffee")

        // Nothing changes before the delay.
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [first, second])
        let filtered = awaitValue(viewModel.$state.eraseToAnyPublisher(), timeout: 2) { state in
            state.entries == [second]
        }
        XCTAssertNotNil(filtered, "The search should apply once typing pauses")
    }

    // MARK: - Tag filter

    func testSelectedTagsNarrowTheListAndCanBeCleared() {
        let work = Fixtures.entry(tags: [.work])
        let workAndSleep = Fixtures.entry(daysAgo: 1, tags: [.work, .sleep])
        let sport = Fixtures.entry(daysAgo: 2, tags: [.sport])
        let viewModel = makeViewModel(MockMoodRepository(entries: [work, workAndSleep, sport]))

        viewModel.toggleTag(.work)
        XCTAssertEqual(viewModel.state.selectedTags, [.work])
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [work, workAndSleep])

        viewModel.toggleTag(.sleep)
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [workAndSleep])

        viewModel.toggleTag(.work)
        XCTAssertEqual(viewModel.state.selectedTags, [.sleep])
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [workAndSleep])

        viewModel.clearTags()
        XCTAssertEqual(viewModel.state.selectedTags, [])
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [work, workAndSleep, sport])
    }

    func testSearchAndTagFilterCombine() {
        let workRelease = Fixtures.entry(tags: [.work], note: "Shipped the release")
        let workMeeting = Fixtures.entry(daysAgo: 1, tags: [.work], note: "Meetings")
        let studyRelease = Fixtures.entry(daysAgo: 2, tags: [.study], note: "Read the release notes")
        let viewModel = makeViewModel(MockMoodRepository(entries: [workRelease, workMeeting, studyRelease]))

        viewModel.toggleTag(.work)
        viewModel.setSearchText("release")

        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [workRelease])
    }

    func testSelectingATagWhileLoadingIsKeptForTheFirstList() {
        let repository = MockMoodRepository(
            entries: [Fixtures.entry(tags: [.sport]), Fixtures.entry(daysAgo: 1, tags: [.work])],
            emitsImmediately: false
        )
        let viewModel = makeViewModel(repository)

        viewModel.toggleTag(.sport)
        XCTAssertEqual(viewModel.state.selectedTags, [.sport])
        XCTAssertEqual(viewModel.state.content, .loading)

        repository.finishLoading()
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries).map(\.tags), [[.sport]])
    }

    func testClearFiltersResetsSearchAndTagsAndReportsTheAppliedQuery() {
        let work = Fixtures.entry(tags: [.work], note: "Meetings")
        let sport = Fixtures.entry(daysAgo: 1, tags: [.sport], note: "Run")
        let viewModel = makeViewModel(MockMoodRepository(entries: [work, sport]))
        viewModel.toggleTag(.work)
        viewModel.setSearchText("  run ")
        XCTAssertEqual(viewModel.state.content, .noMatches)
        XCTAssertEqual(viewModel.state.searchQuery, "run")

        viewModel.clearFilters()

        XCTAssertEqual(viewModel.state.searchQuery, "")
        XCTAssertEqual(viewModel.state.selectedTags, [])
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [work, sport])
    }

    // MARK: - Delete

    func testDeleteCallsTheRepositoryAndTheListFollows() {
        let keep = Fixtures.entry()
        let remove = Fixtures.entry(daysAgo: 1)
        let repository = MockMoodRepository(entries: [keep, remove])
        repository.echoesWrites = true
        let viewModel = makeViewModel(repository)

        var result: Bool?
        viewModel.delete(remove.id) { result = $0 }

        XCTAssertEqual(result, true)
        XCTAssertEqual(repository.deletedIDs, [remove.id])
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [keep])
        XCTAssertNil(viewModel.state.deleteErrorMessage)
    }

    func testFailedDeleteShowsTheErrorAndKeepsTheEntry() {
        let entry = Fixtures.entry()
        let repository = MockMoodRepository(entries: [entry])
        repository.echoesWrites = true
        repository.nextResult = .failure(.writeFailed("disk full"))
        let viewModel = makeViewModel(repository)

        var result: Bool?
        viewModel.delete(entry.id) { result = $0 }

        XCTAssertEqual(result, false, "The swipe action is told the entry is still there")
        XCTAssertEqual(viewModel.state.deleteErrorMessage, RepositoryError.writeFailed("disk full").localizedDescription)
        XCTAssertEqual(weeks(viewModel).flatMap(\.entries), [entry])

        viewModel.dismissDeleteError()
        XCTAssertNil(viewModel.state.deleteErrorMessage)

        // The failed attempt is not left "in flight": a retry reaches the repository.
        repository.nextResult = .success(())
        viewModel.delete(entry.id)
        XCTAssertEqual(repository.deletedIDs, [entry.id, entry.id])
        XCTAssertEqual(viewModel.state.content, .empty)
    }

    func testDeletingAnEntryThatIsAlreadyGoneIsNotAnError() {
        let entry = Fixtures.entry()
        let repository = MockMoodRepository(entries: [entry])
        repository.nextResult = .failure(.notFound(entry.id))
        let viewModel = makeViewModel(repository)

        var result: Bool?
        viewModel.delete(entry.id) { result = $0 }

        XCTAssertNil(viewModel.state.deleteErrorMessage)
        XCTAssertEqual(result, true)
    }

    // MARK: - Memory

    func testViewModelIsDeallocatedWhilePublishersAreStillAlive() {
        let repository = MockMoodRepository(entries: [Fixtures.entry()])
        assertDeallocated({ self.makeViewModel(repository, searchDebounce: HistoryViewModel.debounceOnMain) }) { viewModel in
            viewModel.setSearchText("work")
            viewModel.toggleTag(.work)
            viewModel.delete(UUID())
            repository.send([Fixtures.entry(daysAgo: 1)])
            self.dayChanges.send()
        }
    }
}

private extension HistoryState {
    var entries: [MoodEntry]? {
        if case .weeks(let weeks) = content { return weeks.flatMap(\.entries) }
        return nil
    }
}
