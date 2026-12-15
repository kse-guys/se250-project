import XCTest

/// Mood & Weather is reached from the Insights tab (ADR 014).
final class MoodWeatherUITests: MoodJournalUITestCase {
    func testInsightsCardOpensMoodWeather() {
        let app = launchApp(seed: true)
        openTab(app, "nav.insights")
        let card = element(app, "insights.moodWeather")
        waitForExistence(card)
        card.tap()
        // Demo data has weather on every entry (#6), so the screen shows its pages and the chart.
        waitForExistence(app.navigationBars.buttons["Insights"])
        waitForExistence(element(app, "moodWeather.selector.clear"))
        waitForExistence(element(app, "moodWeather.chart"))
        XCTAssertFalse(element(app, "moodWeather.empty").exists)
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
