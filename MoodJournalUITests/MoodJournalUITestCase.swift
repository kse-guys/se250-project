import XCTest

/// Base class for every Mood Journal UI test (pattern from HW4's `CatinderUITestCase`).
///
/// Accessibility identifiers follow `screen.element`, for example `nav.history`,
/// `log.save` or `history.entry.<uuid>`.
class MoodJournalUITestCase: XCTestCase {
    /// Generous default wait: CI simulators can be very slow, and a predicate wait returns
    /// as soon as its condition holds, so a long timeout costs nothing on a fast machine.
    static let timeout: TimeInterval = 20

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Launching

    /// Launches the app. `reset` passes `-resetData` (empty store); `seed` passes
    /// `-seedDemoData` (about 45 days of fixed demo entries, applied after a reset).
    /// Weather is always off, so no location prompt or network call can make a test flaky.
    @discardableResult
    func launchApp(reset: Bool = true, seed: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-disableWeather")
        if reset { app.launchArguments.append("-resetData") }
        if seed { app.launchArguments.append("-seedDemoData") }
        app.launch()
        return app
    }

    /// Terminates `app` and launches it again without resetting, so the store on disk is kept.
    func relaunch(_ app: XCUIApplication) -> XCUIApplication {
        app.terminate()
        return launchApp(reset: false)
    }

    // MARK: - Finding elements

    /// Any element with the given accessibility identifier.
    func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func openTab(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let tab = element(app, id)
        XCTAssertTrue(tab.waitForExistence(timeout: Self.timeout), "\(id) missing", file: file, line: line)
        tab.tap()
    }

    // MARK: - Waiting

    func waitForExistence(_ element: XCUIElement, timeout: TimeInterval = MoodJournalUITestCase.timeout,
                          file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(element) did not appear", file: file, line: line)
    }

    func waitForDisappearance(_ element: XCUIElement, timeout: TimeInterval = MoodJournalUITestCase.timeout,
                              file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "exists == false")
        let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
        XCTAssertEqual(result, .completed, "\(element) did not disappear", file: file, line: line)
    }
}
