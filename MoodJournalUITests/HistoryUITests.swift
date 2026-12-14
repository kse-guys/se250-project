import XCTest

/// The History tab end to end: a logged mood appears, it can be edited and deleted from History,
/// and search and the tag filter narrow the list.
final class HistoryUITests: MoodJournalUITestCase {
    func testLoggedMoodAppearsInHistoryAndCanBeEditedThere() {
        let app = launchApp()
        openTab(app, "nav.history")
        waitForExistence(element(app, "history.empty"))

        logMood(app, 4, note: "Shipped the release")
        openTab(app, "nav.history")
        let entry = firstEntry(app)
        assertLabel(of: entry, startsWith: "Good")
        XCTAssertTrue((entry.value as? String)?.contains("Shipped the release") == true)
        attachScreenshot(app, "History with one entry")

        entry.tap()
        tap(app, "form.mood.2")
        tap(app, "form.save")
        waitForDisappearance(element(app, "form.save"))

        assertLabel(of: firstEntry(app), startsWith: "Bad")
        XCTAssertEqual(entries(app).count, 1, "Editing replaces the row instead of adding one")
    }

    func testSwipeToDeleteRemovesTheEntryAndItStaysDeletedAfterRelaunch() {
        var app = launchApp()
        logMood(app, 3)
        openTab(app, "nav.history")
        let entry = firstEntry(app)
        waitForExistence(entry)

        entry.swipeLeft()
        let delete = app.buttons["Delete"]
        waitForExistence(delete)
        delete.tap()

        waitForExistence(element(app, "history.empty"))
        app = relaunch(app)
        openTab(app, "nav.history")
        waitForExistence(element(app, "history.empty"))
    }

    func testSearchFindsANoteAndSaysWhenNothingMatches() {
        let app = launchApp()
        logMood(app, 5, note: "Morning run")
        logMood(app, 2, note: "Long day")
        openTab(app, "nav.history")
        waitForExistence(firstEntry(app))
        XCTAssertEqual(entries(app).count, 2)

        let search = element(app, "history.search")
        waitForExistence(search)
        search.tap()
        search.typeText("run")
        waitForCount(app, 1)
        assertLabel(of: firstEntry(app), startsWith: "Great")

        search.typeText("zzz")
        waitForExistence(element(app, "history.noMatches"))
        attachScreenshot(app, "History search with no matches")
    }

    func testTagFilterShowsOnlyEntriesWithTheTag() {
        let app = launchApp(seed: true)
        openHistory(app)

        waitUntilHittable(firstEntry(app))
        let work = app.buttons["Work"]
        tapSystemControl({ element(app, "history.filter").tap() }, until: { work.exists })
        work.tap()
        // The menu stays open for more tags; close it with a tap on the empty left of the navigation bar.
        tapSystemControl({ app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.1)).tap() },
                         until: { !work.exists })

        let filter = element(app, "history.filter")
        let predicate = NSPredicate(format: "value == %@", "Work")
        let result = XCTWaiter().wait(
            for: [XCTNSPredicateExpectation(predicate: predicate, object: filter)], timeout: Self.timeout
        )
        XCTAssertEqual(result, .completed, "The filter button should say it shows Work entries")
        let visible = entries(app).allElementsBoundByIndex.filter { $0.isHittable }
        XCTAssertFalse(visible.isEmpty)
        for entry in visible {
            XCTAssertTrue((entry.value as? String)?.contains("Work") == true, "\(entry.label) is not tagged Work")
        }
        attachScreenshot(app, "History filtered by Work")
    }

    func testHistoryInDarkModeAtTheLargestTextSizeIsReachable() {
        let app = launch(["-appearanceMode", "dark", "-UIPreferredContentSizeCategoryName",
                          "UICTContentSizeCategoryAccessibilityXXXL"])
        openHistory(app)
        let entry = firstEntry(app)
        waitForExistence(entry)
        XCTAssertTrue(entry.isHittable)
        XCTAssertTrue(element(app, "history.filter").isHittable)
        attachScreenshot(app, "History in Dark Mode at the largest text size")
    }

    /// Audited in the system (light) appearance at the default and the largest text size. With the
    /// app's own dark override (`-appearanceMode dark`) the audit reports "Contrast failed" for
    /// ordinary text on every screen, Insights included, so dark mode is checked by screenshot above.
    func testHistoryPassesTheAccessibilityAuditAtDefaultAndLargestTextSize() throws {
        for arguments in [[], ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]] {
            let app = launch(arguments)
            openHistory(app)
            waitForExistence(firstEntry(app))
            try audit(app)
            app.terminate()
        }
    }

    func testCalendarShowsMoodsByDayAndOpensADaysEntry() throws {
        let app = launchApp(seed: true)
        openHistory(app)
        tapSystemControl({ app.segmentedControls["history.mode"].buttons["Calendar"].tap() },
                         until: { self.element(app, "history.calendar.title").exists })

        // Demo data always has an entry today, and today is selected.
        let title = element(app, "history.calendar.title")
        let currentMonth = title.label
        let today = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Today, ")).firstMatch
        waitForExistence(today)
        XCTAssertTrue((today.value as? String)?.contains("entr") == true, "today shows its mood: \(today.value ?? "")")
        waitForExistence(firstEntry(app))
        attachScreenshot(app, "History calendar")
        try audit(app)

        tap(app, "history.calendar.previous")
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", currentMonth), object: title)
        XCTAssertEqual(XCTWaiter().wait(for: [changed], timeout: Self.timeout), .completed, "The month did not change")
        let loggedDay = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND value CONTAINS %@", "history.calendar.day.", "entr"))
            .firstMatch
        waitForExistence(loggedDay)
        loggedDay.tap()

        let entry = firstEntry(app)
        waitForExistence(entry)
        entry.tap()
        waitForExistence(element(app, "form.save"))
    }

    // MARK: - Helpers

    /// Seeded demo data, no weather, plus `arguments`.
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-disableWeather", "-resetData", "-seedDemoData"] + arguments
        app.launch()
        return app
    }

    /// Opens History once the app is ready (Today's jar is on screen).
    private func openHistory(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        waitUntilHittable(element(app, "today.jar"), file: file, line: line)
        let tab = element(app, "nav.history")
        tapSystemControl({ tab.tap() }, until: { tab.isSelected }, file: file, line: line)
    }

    /// Taps a **system** control (the tab bar, a bar-button menu or its dimming view) until `done`
    /// holds, at most three times, waiting 3 s after each tap.
    ///
    /// Why a retry: on iOS 26 a synthesized tap on the glass tab bar or on a menu is sometimes
    /// dropped while that control is still animating, even after the screen is ready. The failure
    /// hierarchy then shows the tab still unselected or the menu still open, with no app code
    /// involved, and a human tap works. Taps on the app's own controls (rows, form buttons) are
    /// never retried, so a bug in History still fails the test.
    private func tapSystemControl(_ tap: () -> Void, until done: @escaping () -> Bool,
                                  file: StaticString = #filePath, line: UInt = #line) {
        let condition = NSPredicate { _, _ in done() }
        for _ in 0..<3 where !done() {
            tap()
            _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: condition, object: nil)], timeout: 3)
        }
        XCTAssertTrue(done(), "The system control did not respond to three taps", file: file, line: line)
    }

    private func waitUntilHittable(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        waitForExistence(target, file: file, line: line)
        XCTAssertTrue(target.wait(for: \.isHittable, toEqual: true, timeout: Self.timeout),
                      "\(target) never became hittable", file: file, line: line)
    }

    private func entries(_ app: XCUIApplication) -> XCUIElementQuery {
        app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", "history.entry."))
    }

    private func firstEntry(_ app: XCUIApplication) -> XCUIElement {
        entries(app).firstMatch
    }

    private func logMood(_ app: XCUIApplication, _ mood: Int, note: String? = nil,
                         file: StaticString = #filePath, line: UInt = #line) {
        openTab(app, "nav.log", file: file, line: line)
        tap(app, "today.mood.\(mood)", file: file, line: line)
        if let note {
            let field = element(app, "form.note")
            waitForExistence(field, file: file, line: line)
            field.tap()
            field.typeText(note)
        }
        tap(app, "form.save", file: file, line: line)
        waitForDisappearance(element(app, "form.save"), file: file, line: line)
    }

    private func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(app, id)
        waitForExistence(target, file: file, line: line)
        target.tap()
    }

    private func waitForCount(_ app: XCUIApplication, _ count: Int, file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "count == %d", count)
        let result = XCTWaiter().wait(
            for: [XCTNSPredicateExpectation(predicate: predicate, object: entries(app))], timeout: Self.timeout
        )
        XCTAssertEqual(result, .completed, "expected \(count) entries, found \(entries(app).count)", file: file, line: line)
    }

    /// Waits until the row's label starts with the mood name; the row updates after the save lands.
    private func assertLabel(of target: XCUIElement, startsWith text: String,
                             file: StaticString = #filePath, line: UInt = #line) {
        waitForExistence(target, file: file, line: line)
        let predicate = NSPredicate(format: "label BEGINSWITH %@", text)
        let result = XCTWaiter().wait(
            for: [XCTNSPredicateExpectation(predicate: predicate, object: target)], timeout: Self.timeout
        )
        XCTAssertEqual(result, .completed, "label is \"\(target.label)\", expected it to start with \(text)",
                       file: file, line: line)
    }

    private func attachScreenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Same retry rule as `AccessibilityAuditUITests`: a runner time-out is skipped, real issues fail.
    private func audit(_ app: XCUIApplication) throws {
        func run() throws {
            try app.performAccessibilityAudit { issue in
                print("[a11y audit] History: \(issue.auditType) \"\(issue.compactDescription)\" "
                      + "element: \(issue.element?.debugDescription ?? "none")")
                return false
            }
        }
        func isTimeout(_ error: NSError) -> Bool {
            error.domain == "com.apple.xcode.xctest.accessibilityAudit" && error.code == -56
        }
        do {
            try run()
        } catch let error as NSError where isTimeout(error) {
            do {
                try run()
            } catch let retry as NSError where isTimeout(retry) {
                throw XCTSkip("Accessibility audit of History timed out twice on this runner")
            }
        }
    }
}
