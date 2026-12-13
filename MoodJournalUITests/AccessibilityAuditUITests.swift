import XCTest

/// Automated accessibility audit (Xcode's `performAccessibilityAudit`, iOS 17+) of the Log tab,
/// the entry form and Mood & Weather: contrast, missing labels, Dynamic Type clipping, hit regions.
/// Replaces the manual VoiceOver / Accessibility Inspector pass of the plan's Task 11.
final class AccessibilityAuditUITests: MoodJournalUITestCase {
    func testLogFormAndMoodWeatherPassAuditOnEmptyStore() throws {
        let app = launchApp()
        try auditLogAndForm(app)
        try auditMoodWeather(app)
    }

    func testLogFormAndMoodWeatherPassAuditWithDemoData() throws {
        let app = launchApp(seed: true)
        try auditLogAndForm(app)
        try auditMoodWeather(app)
    }

    /// Text clipping is only checked at the size the app runs with, so audit once more at the largest one.
    func testLogFormAndMoodWeatherPassAuditAtLargestTextSize() throws {
        let app = XCUIApplication()
        app.launchArguments += [
            "-disableWeather", "-resetData", "-seedDemoData",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ]
        app.launch()
        try auditLogAndForm(app)
        try auditMoodWeather(app)
    }

    // MARK: - Screens

    private func auditLogAndForm(_ app: XCUIApplication) throws {
        openTab(app, "nav.log")
        waitForExistence(element(app, "today.jar"))
        try audit(app, screen: "Log")

        element(app, "today.mood.3").tap()
        let save = element(app, "form.save")
        waitForExistence(save)
        try audit(app, screen: "Entry form")

        element(app, "form.cancel").tap()
        let discard = app.buttons["Discard Changes"]
        if discard.waitForExistence(timeout: 2) { discard.tap() }
        waitForDisappearance(save)
    }

    private func auditMoodWeather(_ app: XCUIApplication) throws {
        openTab(app, "nav.insights")
        let card = element(app, "insights.moodWeather")
        waitForExistence(card)
        card.tap()
        waitForExistence(app.navigationBars.buttons["Insights"])
        try audit(app, screen: "Mood & Weather")
    }

    // MARK: - Audit

    private func audit(_ app: XCUIApplication, screen: String) throws {
        try app.performAccessibilityAudit { issue in
            // Logged so a failure names the screen and the element. Nothing is filtered: the audit
            // found no false positives on these screens. If one appears, ignore it here by exact
            // audit type and element identifier, with a comment saying why.
            print("[a11y audit] \(screen): \(issue.auditType) \"\(issue.compactDescription)\" "
                  + "element: \(issue.element?.debugDescription ?? "none")")
            return false
        }
    }
}
