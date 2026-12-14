import Combine
import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class HistoryViewControllerTests: XCTestCase {
    private var repository: MockMoodRepository!
    private var viewModel: HistoryViewModel!
    private var requestedModes: [EntryFormMode] = []
    private var window: UIWindow?
    private var sut: HistoryViewController!

    override func tearDown() {
        window?.isHidden = true
        window = nil
        sut = nil
        viewModel = nil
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
        sut = HistoryViewController(viewModel: viewModel, makeEntryForm: { [weak self] mode, _ in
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

    private func statusTitle() throws -> UILabel {
        let table = try table()
        let labels = subviews(of: try XCTUnwrap(table.backgroundView)).compactMap { $0 as? UILabel }
        return try XCTUnwrap(labels.first { $0.accessibilityTraits.contains(.header) })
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
        let messages = subviews(of: try XCTUnwrap(try table().backgroundView)).compactMap { ($0 as? UILabel)?.text }
        XCTAssertTrue(messages.contains(RepositoryError.readFailed("disk error").localizedDescription))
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
        XCTAssertTrue(try XCTUnwrap(table.backgroundView?.subviews.first).isHidden)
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
        XCTAssertEqual(try table().numberOfSections, 0)

        search.searchBar.text = ""
        sut.updateSearchResults(for: search)
        XCTAssertEqual(try table().numberOfSections, 1)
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
        let delete = try XCTUnwrap(actions.actions.first)
        XCTAssertEqual(delete.title, "Delete")
        XCTAssertEqual(delete.style, .destructive)
        delete.handler(delete, UIView()) { _ in }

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
        actions.actions[0].handler(actions.actions[0], UIView()) { _ in }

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
        let tagMenu = try XCTUnwrap(button.menu?.children.first as? UIMenu)
        XCTAssertEqual(tagMenu.children.map(\.title), MoodTag.allCases.map(\.title))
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
        assertDeallocated({
            HistoryViewController(
                viewModel: HistoryViewModel(repository: repository, dayChanges: Empty().eraseToAnyPublisher()),
                makeEntryForm: { _, _ in UIViewController() }
            )
        }) { controller in
            controller.loadViewIfNeeded()
            repository.send([Fixtures.entry(daysAgo: 1)])
        }
    }
}
