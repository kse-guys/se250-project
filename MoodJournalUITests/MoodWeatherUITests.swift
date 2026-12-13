import XCTest

/// Mood & Weather is reached from the Insights tab (ADR 014).
final class MoodWeatherUITests: MoodJournalUITestCase {
    func testInsightsCardOpensMoodWeather() {
        let app = launchApp(seed: true)
        openTab(app, "nav.insights")
        let card = element(app, "insights.moodWeather")
        waitForExistence(card)
        card.tap()
        // Demo data has no weather, so the screen shows its empty state; the back button proves the push.
        waitForExistence(app.navigationBars.buttons["Insights"])
        waitForExistence(element(app, "moodWeather.empty"))
    }

    func testEmptyStateAfterReset() {
        let app = launchApp()
        openTab(app, "nav.insights")
        let card = element(app, "insights.moodWeather")
        waitForExistence(card)
        card.tap()
        waitForExistence(element(app, "moodWeather.empty"))
    }
}
