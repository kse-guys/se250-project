import XCTest

/// The Log tab end to end: log a mood from Today, cancel with changes, and edit the latest entry.
final class LogMoodUITests: MoodJournalUITestCase {
    func testLogMoodWithTagAndNoteShowsBallAndLatestCard() {
        let app = launchApp()
        openForm(app, mood: 4)
        tap(app, "form.tag.work")
        type(app, "Shipped the release")
        tap(app, "form.save")

        waitForDisappearance(element(app, "form.save"))
        assertLatest(app, contains: "Good")
        assertLabel(of: element(app, "today.jar"), contains: "1 entry: Good")
    }

    func testCancelWithChangesAsksToDiscard() {
        let app = launchApp()
        openForm(app, mood: 4)
        type(app, "Not sure yet")
        tap(app, "form.cancel")

        let discard = app.buttons["Discard Changes"]
        waitForExistence(discard)
        discard.tap()
        waitForDisappearance(element(app, "form.save"))
    }

    func testEditFromLatestCardChangesMood() {
        let app = launchApp()
        openForm(app, mood: 4)
        tap(app, "form.save")
        waitForDisappearance(element(app, "form.save"))
        assertLatest(app, contains: "Good")

        tap(app, "today.latest")
        tap(app, "form.mood.2")
        tap(app, "form.save")

        waitForDisappearance(element(app, "form.save"))
        assertLatest(app, contains: "Bad")
    }

    /// The persistence check from the leak-check plan (#18): a saved entry is on disk, not only in memory.
    func testLoggedMoodSurvivesARelaunch() {
        var app = launchApp()
        openForm(app, mood: 4)
        tap(app, "form.tag.work")
        type(app, "Still here after relaunch")
        tap(app, "form.save")
        waitForDisappearance(element(app, "form.save"))
        assertLatest(app, contains: "Good")

        app = relaunch(app)

        openTab(app, "nav.log")
        assertLatest(app, contains: "Good")
        assertLabel(of: element(app, "today.jar"), contains: "1 entry: Good")
        openTab(app, "nav.history")
        let entries = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", "history.entry."))
        waitForExistence(entries.firstMatch)
        XCTAssertEqual(entries.count, 1)
        XCTAssertTrue((entries.firstMatch.value as? String)?.contains("Still here after relaunch") == true,
                      "the note was not restored: \(String(describing: entries.firstMatch.value))")
    }

    // MARK: - Helpers

    private func openForm(_ app: XCUIApplication, mood: Int, file: StaticString = #filePath, line: UInt = #line) {
        openTab(app, "nav.log", file: file, line: line)
        tap(app, "today.mood.\(mood)", file: file, line: line)
        waitForExistence(element(app, "form.save"), file: file, line: line)
    }

    private func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(app, id)
        waitForExistence(target, file: file, line: line)
        target.tap()
    }

    private func type(_ app: XCUIApplication, _ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let note = element(app, "form.note")
        waitForExistence(note, file: file, line: line)
        note.tap()
        note.typeText(text)
    }

    /// Waits for the latest card's label to mention `mood`; the card re-renders after the save lands.
    private func assertLatest(_ app: XCUIApplication, contains mood: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        assertLabel(of: element(app, "today.latest"), contains: mood, file: file, line: line)
    }

    /// Waits until `target`'s accessibility label contains `text`.
    private func assertLabel(of target: XCUIElement, contains text: String,
                             file: StaticString = #filePath, line: UInt = #line) {
        waitForExistence(target, file: file, line: line)
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        let result = XCTWaiter().wait(
            for: [XCTNSPredicateExpectation(predicate: predicate, object: target)], timeout: Self.timeout
        )
        XCTAssertEqual(result, .completed, "\(target.identifier) label is \"\(target.label)\", expected \(text)",
                       file: file, line: line)
    }
}
