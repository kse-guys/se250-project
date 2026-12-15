import Combine
import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class HistoryViewControllerTests: XCTestCase {
    private var repository: MockMoodRepository!
    private var viewModel: HistoryViewModel!
    private var calendarViewModel: MoodCalendarViewModel!
    private var requestedModes: [EntryFormMode] = []
    private var window: UIWindow?
    private var sut: HistoryViewController!

    override func tearDown() {
        window?.isHidden = true
        window = nil
        sut = nil
        viewModel = nil
        calendarViewModel = nil
        repository = nil
        requestedModes = []
        super.tearDown()
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    private func makeSUT(
        entries: [MoodEntry] = [],
        loadOutcome: LoadOutcome? = nil,
        emitsImmediately: Bool = true
    ) {
        repository = MockMoodRepository(entries: entries, loadOutcome: loadOutcome, emitsImmediately: emitsImmediately)
        repository.echoesWrites = true
        viewModel = HistoryViewModel(
            repository: repository,
            calendar: Self.calendar,
            now: { Fixtures.referenceDate },
            dayChanges: Empty().eraseToAnyPublisher(),
            searchDebounce: { $0 }
        )
        calendarViewModel = MoodCalendarViewModel(
            repository: repository,
            calendar: Self.calendar,
            now: { Fixtures.referenceDate },
            dayChanges: Empty().eraseToAnyPublisher()
        )
        sut = HistoryViewController(viewModel: viewModel, calendarViewModel: calendarViewModel, makeEntryForm: { [weak self] mode, _ in
            self?.requestedModes.append(mode)
            return UIViewController()
        })
    }

    /// Puts History in a window inside a navigation controller, like the tab, and waits for it.
    private func showSUT() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UINavigationController(rootViewController: sut)
        window.makeKeyAndVisible()
        self.window = window
        waitUntil { sut.viewIfLoaded?.window != nil }
        sut.view.layoutIfNeeded()
    }

    private func waitUntil(
        timeout: TimeInterval = 2, file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool
    ) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        if !condition() { XCTFail("timed out waiting for the condition after \(timeout) s", file: file, line: line) }
    }

    private func subviews(of view: UIView) -> [UIView] {
        view.subviews + view.subviews.flatMap { subviews(of: $0) }
    }

    private func element<T: UIView>(_ id: String, as type: T.Type = T.self) throws -> T {
        let all = [sut.view!] + subviews(of: sut.view)
        return try XCTUnwrap(all.first { $0.accessibilityIdentifier == id } as? T, "no \(T.self) with id \(id)")
    }

    private func table() throws -> UITableView {
        try element("history.table")
    }

    /// The status overlay: the stack that holds the spinner, title, message and Clear Filters.
    private func statusView() throws -> UIStackView {
        let spinner: UIActivityIndicatorView = try element("history.loading")
        return try XCTUnwrap(spinner.superview as? UIStackView)
    }

    private func statusTitle() throws -> UILabel {
        let labels = try statusView().arrangedSubviews.compactMap { $0 as? UILabel }
        return try XCTUnwrap(labels.first { $0.accessibilityTraits.contains(.header) })
    }

    private func statusTexts() throws -> [String] {
        try statusView().arrangedSubviews.compactMap { ($0 as? UILabel)?.text }
    }

    // MARK: - States

    func testLoadingShowsTheSpinnerThenTheEmptyMessage() throws {
        makeSUT(emitsImmediately: false)
        sut.loadViewIfNeeded()
        let spinner: UIActivityIndicatorView = try element("history.loading")
        XCTAssertTrue(spinner.isAnimating)

        repository.finishLoading()

        let title = try statusTitle()
        XCTAssertEqual(title.accessibilityIdentifier, "history.empty")
        XCTAssertEqual(title.text, "No entries yet")
        XCTAssertFalse(spinner.isAnimating)
        XCTAssertEqual(try table().numberOfSections, 0)
    }

    func testFailedReadShowsTheRepositoryMessage() throws {
        makeSUT(loadOutcome: .readFailed("disk error"))
        sut.loadViewIfNeeded()

        let title = try statusTitle()
        XCTAssertEqual(title.accessibilityIdentifier, "history.error")
        XCTAssertTrue(try statusTexts().contains(RepositoryError.readFailed("disk error").localizedDescription))
        XCTAssertTrue(try element("history.clearFilters", as: UIButton.self).isHidden)
    }

    func testWeeksBecomeSectionsWithTitlesAndTheStatusIsHidden() throws {
        makeSUT(entries: [Fixtures.entry(), Fixtures.entry(daysAgo: 1), Fixtures.entry(daysAgo: 2)])
        try showSUT()
        let table = try table()

        XCTAssertEqual(table.numberOfSections, 2)
        XCTAssertEqual(table.numberOfRows(inSection: 0), 2)
        XCTAssertEqual(table.numberOfRows(inSection: 1), 1)
        XCTAssertEqual(table.dataSource?.tableView?(table, titleForHeaderInSection: 0), "This week")
        XCTAssertEqual(table.dataSource?.tableView?(table, titleForHeaderInSection: 1), "Last week")
        XCTAssertTrue(try statusView().isHidden)
    }

    func testCellIsOneVoiceOverElementWithMoodDateTagsAndNote() throws {
        let entry = Fixtures.entry(mood: .great, tags: [.sport, .friends], note: "Morning run")
        makeSUT(entries: [entry])
        try showSUT()

        let cell = try XCTUnwrap(try table().cellForRow(at: IndexPath(row: 0, section: 0)))
        XCTAssertTrue(cell.isAccessibilityElement)
        XCTAssertEqual(cell.accessibilityIdentifier, "history.entry.\(entry.id.uuidString)")
        XCTAssertTrue(cell.accessibilityLabel?.hasPrefix("Great, ") == true)
        XCTAssertEqual(cell.accessibilityValue, "Tags: Sport, Friends. Note: Morning run")
        let texts = subviews(of: cell.contentView).compactMap { ($0 as? UILabel)?.text }
        XCTAssertTrue(texts.contains("Great"))
        XCTAssertTrue(texts.contains("Morning run"))
    }

    func testEditedEntryIsUpdatedInPlace() throws {
        var entry = Fixtures.entry(mood: .good)
        makeSUT(entries: [entry])
        try showSUT()
        let table = try table()

        entry.mood = .bad
        _ = repository.update(entry)
        table.layoutIfNeeded()

        let cell = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 0, section: 0)))
        XCTAssertTrue(cell.accessibilityLabel?.hasPrefix("Bad, ") == true)
        XCTAssertEqual(table.numberOfRows(inSection: 0), 1)
    }

    func testSearchWithNoResultsShowsTheNoMatchesMessage() throws {
        makeSUT(entries: [Fixtures.entry(note: "Quiet day")])
        try showSUT()
        let search = try XCTUnwrap(sut.navigationItem.searchController)

        search.searchBar.text = "exam"
        sut.updateSearchResults(for: search)

        XCTAssertEqual(try statusTitle().accessibilityIdentifier, "history.noMatches")
        XCTAssertTrue(try statusTexts().contains("No entries match “exam”. Try another word."))
        XCTAssertEqual(try table().numberOfSections, 0)

        search.searchBar.text = ""
        sut.updateSearchResults(for: search)
        XCTAssertEqual(try table().numberOfSections, 1)
    }

    func testNoMatchesMessageSaysWhatIsFiltering() {
        XCTAssertEqual(HistoryViewController.noMatchesMessage(query: "run", tags: []),
                       "No entries match “run”. Try another word.")
        XCTAssertEqual(HistoryViewController.noMatchesMessage(query: "", tags: [.work]),
                       "No entries have the tag Work.")
        XCTAssertEqual(HistoryViewController.noMatchesMessage(query: "", tags: [.study, .sleep]),
                       "No entries have all of the tags Sleep and Study.")
        XCTAssertEqual(HistoryViewController.noMatchesMessage(query: "run", tags: [.work]),
                       "No entries with the tag Work match “run”.")
    }

    func testClearFiltersButtonResetsTheSearchBarAndTheTags() throws {
        makeSUT(entries: [Fixtures.entry(tags: [.sport], note: "Run")])
        try showSUT()
        let search = try XCTUnwrap(sut.navigationItem.searchController)
        viewModel.toggleTag(.work)
        search.searchBar.text = "run"
        sut.updateSearchResults(for: search)
        let clear: UIButton = try element("history.clearFilters")
        XCTAssertFalse(clear.isHidden)
        XCTAssertTrue(try statusTexts().contains("No entries with the tag Work match “run”."))

        clear.sendActions(for: .primaryActionTriggered)

        XCTAssertEqual(search.searchBar.text, "")
        XCTAssertEqual(viewModel.state.selectedTags, [])
        XCTAssertEqual(try table().numberOfSections, 1)
        XCTAssertTrue(try statusView().isHidden)
    }

    // MARK: - Actions

    func testTappingARowOpensTheEditFormForThatEntry() throws {
        let entry = Fixtures.entry(mood: .okay)
        makeSUT(entries: [entry, Fixtures.entry(daysAgo: 1)])
        try showSUT()
        let table = try table()

        table.delegate?.tableView?(table, didSelectRowAt: IndexPath(row: 0, section: 0))

        XCTAssertEqual(requestedModes, [.edit(entry)])
        waitUntil { sut.presentedViewController != nil }
    }

    func testTappingWhileTheFormIsOpenDoesNotOpenASecondForm() throws {
        makeSUT(entries: [Fixtures.entry()])
        try showSUT()
        let table = try table()
        table.delegate?.tableView?(table, didSelectRowAt: IndexPath(row: 0, section: 0))
        waitUntil { sut.presentedViewController != nil }

        table.delegate?.tableView?(table, didSelectRowAt: IndexPath(row: 0, section: 0))

        XCTAssertEqual(requestedModes.count, 1)
    }

    func testSwipeToDeleteRemovesTheEntry() throws {
        let keep = Fixtures.entry()
        let remove = Fixtures.entry(daysAgo: 1)
        makeSUT(entries: [keep, remove])
        try showSUT()
        let table = try table()
        XCTAssertTrue(table.dataSource?.tableView?(table, canEditRowAt: IndexPath(row: 1, section: 0)) == true)

        let actions = try XCTUnwrap(
            table.delegate?.tableView?(table, trailingSwipeActionsConfigurationForRowAt: IndexPath(row: 1, section: 0))
        )
        XCTAssertFalse(actions.performsFirstActionWithFullSwipe, "A full swipe must not delete by itself")
        let delete = try XCTUnwrap(actions.actions.first)
        XCTAssertEqual(delete.title, "Delete")
        XCTAssertEqual(delete.style, .destructive)
        var reported: Bool?
        delete.handler(delete, UIView()) { reported = $0 }

        XCTAssertEqual(reported, true)
        XCTAssertEqual(repository.deletedIDs, [remove.id])
        XCTAssertEqual(table.numberOfRows(inSection: 0), 1)
    }

    func testFailedDeleteShowsAnAlertAndOKDismissesTheError() throws {
        let entry = Fixtures.entry()
        makeSUT(entries: [entry])
        try showSUT()
        repository.nextResult = .failure(.writeFailed("disk full"))
        let table = try table()
        let actions = try XCTUnwrap(
            table.delegate?.tableView?(table, trailingSwipeActionsConfigurationForRowAt: IndexPath(row: 0, section: 0))
        )
        var reported: Bool?
        actions.actions[0].handler(actions.actions[0], UIView()) { reported = $0 }
        XCTAssertEqual(reported, false, "The row slides back because the entry is still there")

        waitUntil { sut.presentedViewController is UIAlertController }
        let alert = try XCTUnwrap(sut.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.title, "Couldn't Delete")
        XCTAssertEqual(alert.message, RepositoryError.writeFailed("disk full").localizedDescription)
        XCTAssertEqual(table.numberOfRows(inSection: 0), 1)
    }

    func testFilterMenuShowsEveryTagAndMarksTheSelectedOnes() throws {
        makeSUT(entries: [Fixtures.entry(tags: [.work]), Fixtures.entry(daysAgo: 1, tags: [.sport])])
        try showSUT()
        let button = try XCTUnwrap(sut.navigationItem.rightBarButtonItem)
        XCTAssertEqual(button.accessibilityIdentifier, "history.filter")
        XCTAssertEqual(button.accessibilityValue, "All entries")

        // The menu's actions call the view model; select through it, as the menu would.
        XCTAssertEqual(button.menu?.title, "Show entries with all selected tags")
        let tagMenu = try XCTUnwrap(button.menu?.children.first as? UIMenu)
        XCTAssertEqual(tagMenu.children.map(\.title), MoodTag.allCases.map(\.title))
        XCTAssertTrue(tagMenu.children.allSatisfy { ($0 as? UIAction)?.attributes.contains(.keepsMenuPresented) == true })
        viewModel.toggleTag(.work)

        let updated = try XCTUnwrap(button.menu?.children.first as? UIMenu)
        let states = updated.children.compactMap { ($0 as? UIAction)?.state }
        XCTAssertEqual(states, [.off, .on, .off, .off, .off])
        XCTAssertEqual(button.accessibilityValue, "Work")
        XCTAssertEqual(try table().numberOfRows(inSection: 0), 1)
        let showAll = try XCTUnwrap(button.menu?.children.last as? UIAction)
        XCTAssertFalse(showAll.attributes.contains(.disabled))
    }

    // MARK: - Memory

    func testControllerAndViewModelAreDeallocated() {
        makeSUT(entries: [Fixtures.entry()])
        let repository = repository!
        sut = nil
        viewModel = nil
        calendarViewModel = nil
        assertDeallocated({
            HistoryViewController(
                viewModel: HistoryViewModel(repository: repository, dayChanges: Empty().eraseToAnyPublisher()),
                calendarViewModel: MoodCalendarViewModel(repository: repository, dayChanges: Empty().eraseToAnyPublisher()),
                makeEntryForm: { _, _ in UIViewController() }
            )
        }) { controller in
            controller.loadViewIfNeeded()
            let mode = controller.navigationItem.titleView as? UISegmentedControl
            mode?.selectedSegmentIndex = 1
            mode?.sendActions(for: .valueChanged)
            repository.send([Fixtures.entry(daysAgo: 1)])
        }
    }

    // MARK: - Calendar mode

    private func showCalendar() throws -> UIView {
        let mode = try XCTUnwrap(sut.navigationItem.titleView as? UISegmentedControl)
        XCTAssertEqual(mode.accessibilityIdentifier, "history.mode")
        mode.selectedSegmentIndex = 1
        mode.sendActions(for: .valueChanged)
        let calendar: UIView = try element("history.calendar")
        calendar.layoutIfNeeded()
        let table: UITableView = try element("history.calendar.table")
        table.layoutIfNeeded()
        return calendar
    }

    private func calendarDay(_ day: Int) throws -> MoodCalendarDayView {
        try element("history.calendar.day.\(day)")
    }

    func testCalendarModeHidesSearchAndFilterAndListModeBringsThemBack() throws {
        makeSUT(entries: [Fixtures.entry()])
        try showSUT()

        let calendar = try showCalendar()
        XCTAssertTrue(sut.isShowingCalendar)
        XCTAssertFalse(calendar.isHidden)
        XCTAssertNil(sut.navigationItem.searchController)
        XCTAssertNil(sut.navigationItem.rightBarButtonItem)

        let mode = try XCTUnwrap(sut.navigationItem.titleView as? UISegmentedControl)
        mode.selectedSegmentIndex = 0
        mode.sendActions(for: .valueChanged)
        XCTAssertTrue(calendar.isHidden)
        XCTAssertNotNil(sut.navigationItem.searchController)
        XCTAssertEqual(sut.navigationItem.rightBarButtonItem?.accessibilityIdentifier, "history.filter")
    }

    func testCalendarShowsTheMonthWithMoodsAndReadsEachDay() throws {
        makeSUT(entries: [Fixtures.entry(mood: .great), Fixtures.entry(mood: .great), Fixtures.entry(daysAgo: 1, mood: .bad)])
        try showSUT()
        _ = try showCalendar()

        XCTAssertEqual((try element("history.calendar.title") as UILabel).text, "December 2026")
        XCTAssertEqual((try element("history.calendar.summary") as UILabel).text, "1 day logged · average Great")
        let today = try calendarDay(1)
        // The full date follows the device's locale; the prefix and year are stable.
        XCTAssertTrue(today.accessibilityLabel?.hasPrefix("Today, ") == true)
        XCTAssertTrue(today.accessibilityLabel?.contains("2026") == true)
        XCTAssertEqual(today.accessibilityValue, "Great, 2 entries")
        XCTAssertTrue(today.accessibilityTraits.contains(.selected))
        XCTAssertEqual(try calendarDay(2).accessibilityValue, "No entries")
        XCTAssertFalse(try calendarDay(2).isEnabled, "Future days can't be picked")
        XCTAssertFalse((try element("history.calendar.next") as UIButton).isEnabled)
    }

    func testPreviousMonthAndPickingADayListsThatDaysEntriesAndOpensTheEditor() throws {
        let november30 = Fixtures.entry(daysAgo: 1, mood: .bad, note: "Long day")
        makeSUT(entries: [Fixtures.entry(), november30])
        try showSUT()
        _ = try showCalendar()

        (try element("history.calendar.previous") as UIButton).sendActions(for: .touchUpInside)
        (try element("history.calendar.table") as UITableView).layoutIfNeeded()
        XCTAssertEqual((try element("history.calendar.title") as UILabel).text, "November 2026")
        try calendarDay(30).sendActions(for: .touchUpInside)

        let table: UITableView = try element("history.calendar.table")
        table.layoutIfNeeded()
        XCTAssertEqual(table.numberOfSections, 2)
        let header = table.dataSource?.tableView?(table, titleForHeaderInSection: 1) ?? ""
        XCTAssertTrue(header.contains("30"), "The header names the picked day: \(header)")
        let cell = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 0, section: 1)))
        XCTAssertEqual(cell.accessibilityIdentifier, "history.entry.\(november30.id.uuidString)")

        table.delegate?.tableView?(table, didSelectRowAt: IndexPath(row: 0, section: 1))
        XCTAssertEqual(requestedModes, [.edit(november30)])
        waitUntil { sut.presentedViewController != nil }
    }

    func testCalendarSummaryForAnEmptyMonth() {
        let empty = MoodCalendar.month(containing: Fixtures.referenceDate, entries: [], calendar: Self.calendar,
                                       now: Fixtures.referenceDate)
        XCTAssertEqual(MoodCalendarView.summary(empty), "No moods logged this month.")
    }
}
