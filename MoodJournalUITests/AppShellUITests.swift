import XCTest

/// Smoke test for the app shell: the four tabs exist and can be opened.
final class AppShellUITests: MoodJournalUITestCase {
    func testAllFourTabsCanBeOpened() {
        let app = launchApp()
        for id in ["nav.log", "nav.history", "nav.insights", "nav.settings"] {
            openTab(app, id)
            XCTAssertTrue(element(app, id).isSelected, "\(id) should be selected after tapping it")
        }
    }

    func testLogHistoryAndInsightsStayInSyncAfterEditingAndDeleting() {
        let app = launchApp()
        let good = element(app, "today.mood.4")
        waitForExistence(good)
        good.tap()
        let save = element(app, "form.save")
        waitForExistence(save)
        save.tap()
        waitForDisappearance(save)

        openTab(app, "nav.insights")
        assertAverages(app, value: "4 out of 5")

        openTab(app, "nav.history")
        let entries = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", "history.entry."))
        let entry = entries.firstMatch
        waitForExistence(entry)
        XCTAssertTrue(entry.label.hasPrefix("Good"))
        let entryID = entry.identifier
        entry.tap()
        let bad = element(app, "form.mood.2")
        waitForExistence(bad)
        bad.tap()
        save.tap()
        waitForDisappearance(save)

        let updatedEntry = app.cells[entryID]
        waitForExistence(updatedEntry)
        XCTAssertTrue(updatedEntry.label.hasPrefix("Bad"))
        XCTAssertEqual(entries.count, 1)

        openTab(app, "nav.log")
        let latest = element(app, "today.latest")
        waitForExistence(latest)
        XCTAssertTrue(latest.label.contains("Bad"))

        openTab(app, "nav.insights")
        assertAverages(app, value: "2 out of 5")

        openTab(app, "nav.history")
        updatedEntry.swipeLeft()
        let delete = app.buttons["Delete"]
        waitForExistence(delete)
        delete.tap()
        waitForExistence(element(app, "history.empty"))

        openTab(app, "nav.insights")
        waitForExistence(element(app, "insights.empty"))

        openTab(app, "nav.log")
        XCTAssertTrue(latest.wait(for: \.label, toEqual: "Tap a mood above to log how you feel.", timeout: Self.timeout))
        XCTAssertEqual(element(app, "today.jar").label, "Today, no entries yet")
    }

    private func assertAverages(_ app: XCUIApplication, value: String) {
        for id in ["insights.weeklyAverage", "insights.monthlyAverage"] {
            let average = element(app, id)
            waitForExistence(average)
            XCTAssertEqual(average.value as? String, value)
        }
    }
}
