import XCTest

final class SettingsUITests: MoodJournalUITestCase {
    func testGrantedReminderShowsTimeAndTurningItOffHidesTime() {
        let app = launchSettings(authorization: "granted")
        let toggle = app.switches["settings.reminder.toggle"]
        waitForExistence(toggle)
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: Self.timeout))
        toggle.tap()

        let time = element(app, "settings.reminder.time")
        waitForExistence(time)
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.tap()
        waitForDisappearance(time)
        XCTAssertEqual(toggle.value as? String, "0")
    }

    func testDeniedReminderShowsOpenSettingsAndStaysOff() {
        let app = launchSettings(authorization: "denied")
        let toggle = app.switches["settings.reminder.toggle"]
        waitForExistence(toggle)
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: Self.timeout))
        toggle.tap()

        waitForExistence(element(app, "settings.openSettings"))
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(element(app, "settings.reminder.time").exists)
    }

    func testReplacingAndDeletingJournalRefreshesAllThreeTabs() {
        let app = launchSettings(authorization: "granted")
        let demo = element(app, "settings.demoData")
        waitForExistence(demo)
        demo.tap()
        let replace = app.buttons["Replace All Entries"]
        waitForExistence(replace)
        replace.tap()
        let status = element(app, "settings.journal.status")
        waitForExistence(status)
        XCTAssertTrue(status.label.hasSuffix("demo entries."), status.label)

        let historyEntries = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", "history.entry."))
        openTab(app, "nav.history")
        waitForExistence(historyEntries.firstMatch)
        openTab(app, "nav.insights")
        waitForExistence(element(app, "insights.weeklyAverage"))
        openTab(app, "nav.log")
        let jar = element(app, "today.jar")
        waitForExistence(jar)
        XCTAssertNotEqual(jar.label, "Today, no entries yet")

        openTab(app, "nav.settings")
        let delete = element(app, "settings.deleteAll")
        waitForExistence(delete)
        delete.tap()
        let cancel = app.buttons["Cancel"]
        waitForExistence(cancel)
        cancel.tap()
        openTab(app, "nav.history")
        waitForExistence(historyEntries.firstMatch)

        openTab(app, "nav.settings")
        delete.tap()
        let confirm = app.buttons["Delete All Entries"]
        waitForExistence(confirm)
        confirm.tap()
        XCTAssertTrue(status.wait(for: \.label, toEqual: "All entries deleted.", timeout: Self.timeout))

        openTab(app, "nav.history")
        waitForExistence(element(app, "history.empty"))
        openTab(app, "nav.insights")
        waitForExistence(element(app, "insights.empty"))
        openTab(app, "nav.log")
        XCTAssertTrue(jar.wait(for: \.label, toEqual: "Today, no entries yet", timeout: Self.timeout))
    }

    private func launchSettings(authorization: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-resetData", "-disableWeather", "-uiTestNotifications", authorization]
        app.launch()
        openTab(app, "nav.settings")
        waitForExistence(app.navigationBars["Settings"])
        return app
    }
}
