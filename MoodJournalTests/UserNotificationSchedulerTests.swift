import UserNotifications
import XCTest
@testable import MoodJournal

@MainActor
final class UserNotificationSchedulerTests: XCTestCase {
    func testRequestRepeatsAtLocalTimeWithStableIdentifier() throws {
        let request = UserNotificationScheduler.makeRequest(
            at: DateComponents(year: 2026, month: 12, day: 14, hour: 20, minute: 35)
        )
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertTrue(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents, DateComponents(hour: 20, minute: 35))
        XCTAssertEqual(request.identifier, "daily-mood-reminder")
        XCTAssertEqual(request.content.title, "How are you feeling?")
        XCTAssertNotNil(request.content.sound)
    }
}
