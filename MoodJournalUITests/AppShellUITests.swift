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
}
