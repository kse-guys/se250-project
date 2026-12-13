# Research: daily reminder (UserNotifications) — input for the Settings design

Date: 2026-12-13. Checked against Apple documentation JSON and the local Xcode 26.5 / iOS 26.5 SDK headers. Items marked **[unverified]** come from community practice, not Apple docs.

## Facts that shape the design

- `UNUserNotificationCenter` and `UNNotificationSettings` cannot be instantiated (`init NS_UNAVAILABLE`), so the real service must sit behind our own protocol. Tests use a fake.
- The completion handlers for `requestAuthorization`, `getNotificationSettings`, `getPendingNotificationRequests` and `add` are `@Sendable` and **may run on a background thread**. Pass only value types (`Bool`, `UNAuthorizationStatus`, `DateComponents`) across, and hop to main.
- `Future` runs immediately at init. Wrap it in `Deferred { Future { … } }` so that creating the publisher does not show the permission prompt.
- The prompt appears only once. With `.denied`, `requestAuthorization` returns `false` with no UI. The Settings screen must read the status and offer "Open Settings":
  `UIApplication.openNotificationSettingsURLString` (iOS 16+).
- Treat `.authorized` and `.provisional` as "can schedule". `.ephemeral` is for App Clips only.
- **Re-read the status when the app returns to the foreground**, because the user may have changed it in Settings **[standard practice]**.
- **Daily repeat:** `UNCalendarNotificationTrigger(dateMatching: DateComponents(hour:minute:), repeats: true)`. Pass only hour and minute, or the trigger fires once.
- A fixed request identifier makes re-scheduling an upsert: a matching identifier replaces the pending request. Use `removePendingNotificationRequests(withIdentifiers:)` to cancel.
- **Read the reminder back:** `getPendingNotificationRequests` → `trigger as? UNCalendarNotificationTrigger` → `dateComponents.hour/minute`. Removal is asynchronous, so update local state optimistically.
- **Foreground banner:** set `UNUserNotificationCenter.current().delegate` before launch finishes (in the app delegate; the property is `weak`) and implement `willPresent` → `[.banner, .list, .sound]`. Under the MainActor default, use a `nonisolated` completion-handler variant **[verify in build]**.
- **HIG:** ask for permission in context, only when the user turns the reminder switch on, never at launch. If permission is denied, flip the switch back and show the Open-Settings hint. Use a compact time picker in an inset-grouped list.
- **UI tests:** notification permission cannot be reset by `simctl privacy` or `resetAuthorizationStatus`. Use a launch argument that injects a fake scheduler (e.g. `-uiTestFakeNotifications granted|denied`). If needed, tap the SpringBoard "Allow" button.

## Protocol adjustment to consider

The originally proposed protocol does not expose the authorization status, but the Settings screen needs it (the `.denied` state). Candidate:

```swift
@MainActor
protocol NotificationScheduler: AnyObject {
    func authorizationStatus() -> AnyPublisher<ReminderAuthorization, Never>   // notDetermined / allowed / denied
    func requestAuthorization() -> AnyPublisher<Bool, Never>
    func currentReminder() -> AnyPublisher<DateComponents?, Never>
    func scheduleDailyReminder(at time: DateComponents) -> AnyPublisher<Void, Error>
    func cancelDailyReminder()
}
```

## Sources

- https://developer.apple.com/documentation/usernotifications/unusernotificationcenter
- https://developer.apple.com/documentation/usernotifications/uncalendarnotificationtrigger
- https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications
- https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app
- https://developer.apple.com/documentation/usernotifications/unusernotificationcenterdelegate/usernotificationcenter(_:willpresent:withcompletionhandler:)
- https://developer.apple.com/documentation/uikit/uiapplication/opennotificationsettingsurlstring
- https://developer.apple.com/documentation/combine/future
- https://developer.apple.com/design/human-interface-guidelines/settings
- https://developer.apple.com/design/human-interface-guidelines/pickers
- https://developer.apple.com/design/human-interface-guidelines/privacy
