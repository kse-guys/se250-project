import XCTest

final class InsightsUITests: MoodJournalUITestCase {
    func testLoggingGoodMoodUpdatesInsightsAndCanOpenWeather() {
        let app = launchApp()
        openTab(app, "nav.insights")
        waitForExistence(element(app, "insights.empty"))
        openTab(app, "nav.log")
        let good = element(app, "today.mood.4")
        waitForExistence(good)
        good.tap()
        let save = element(app, "form.save")
        waitForExistence(save)
        save.tap()
        waitForDisappearance(save)

        openTab(app, "nav.insights")
        for id in ["insights.weeklyAverage", "insights.monthlyAverage"] {
            let average = element(app, id)
            waitForExistence(average)
            XCTAssertEqual(average.label, "Good")
            XCTAssertEqual(average.value as? String, "4 out of 5")
        }
        XCTAssertEqual(element(app, "insights.streak").label, "1 day")
        XCTAssertEqual(element(app, "insights.chart.day.6").value as? String, "4 out of 5")
        XCTAssertEqual(element(app, "insights.chart.day.5").value as? String, "No entry")

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Insights after logging a Good mood"
        attachment.lifetime = .keepAlways
        add(attachment)

        let weather = element(app, "insights.moodWeather")
        waitForExistence(weather)
        weather.tap()
        waitForExistence(element(app, "moodWeather.empty"))
        app.navigationBars.buttons["Insights"].tap()
        waitForExistence(element(app, "insights.weeklyAverage"))
    }

    func testSeededTagsShowThreePodiumPositionsAndLowestAverage() {
        let app = launchApp(seed: true)
        openTab(app, "nav.insights")
        let lowest = element(app, "insights.tags.lowest")
        waitForExistence(lowest)
        for _ in 0..<3 where !lowest.isHittable { app.swipeUp() }
        XCTAssertTrue(lowest.isHittable)
        XCTAssertTrue(lowest.label.hasPrefix("Lowest average:"))

        let first = element(app, "insights.tags.position.1")
        let second = element(app, "insights.tags.position.2")
        let third = element(app, "insights.tags.position.3")
        for place in [first, second, third] {
            waitForExistence(place)
            XCTAssertTrue((place.value as? String)?.hasSuffix("out of 5") == true)
        }
        XCTAssertTrue(second.frame.midX < first.frame.midX)
        XCTAssertTrue(first.frame.midX < third.frame.midX)

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Mood by tag podium"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testSeededChartIsReachableInDarkModeAtLargestTextSize() {
        let app = XCUIApplication()
        app.launchArguments += [
            "-disableWeather", "-resetData", "-seedDemoData",
            "-appearanceMode", "dark",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        app.launch()
        openTab(app, "nav.insights")
        waitForExistence(element(app, "insights.weeklyAverage"))
        let today = element(app, "insights.chart.day.6")
        for _ in 0..<3 where !today.isHittable { app.swipeUp() }
        XCTAssertTrue(today.isHittable)
        XCTAssertTrue((today.value as? String)?.contains("out of 5") == true)

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Insights chart in Dark Mode at largest text size"
        attachment.lifetime = .keepAlways
        add(attachment)

        let first = element(app, "insights.tags.position.1")
        let second = element(app, "insights.tags.position.2")
        for _ in 0..<3 where !second.isHittable { app.swipeUp() }
        XCTAssertTrue(second.isHittable)
        XCTAssertTrue(first.frame.midY < second.frame.midY)
    }
}
