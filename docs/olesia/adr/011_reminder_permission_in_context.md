# ADR 011 — Daily reminder: permission in context, the system is the source of truth

- Status: **Accepted.** Decided by Olesia (Member 2) on 2026-12-13. Member 1 handed the reminder service over the same day.
- Related: [Settings design §5.2](../specs/2026-12-13-settings-design.md), [notifications research](../research/2026-12-13-notifications-research.md)

## Context

The roadmap's daily reminder is a local notification. HIG says to ask for permission in context, not at launch. `UNUserNotificationCenter` cannot be created in tests, and its callbacks may arrive on a background thread.

## Decision

1. **Ask in context.** Permission is requested only when the user turns the reminder on. If it is denied, the switch goes back off and a footer appears with "Open Settings" (`openNotificationSettingsURLString`).
2. **One repeating request:**
   - identifier `daily-mood-reminder`;
   - `UNCalendarNotificationTrigger(hour, minute, repeats: true)`;
   - the default time is 20:00;
   - rescheduling with the same id replaces the request.
3. **The source of truth is the system** (pending requests and authorization status), not `UserDefaults`. The screen re-reads it on appear and when the app returns to the foreground.
4. **Two protocol layers:**
   - `NotificationScheduler`, used by the view model and faked in its tests;
   - `UserNotificationCenterClient`, a thin wrapper of `UNUserNotificationCenter` that is faked to test the request mapping.

   Completion handlers pass only value types and deliver on main. `Deferred { Future }` keeps creating a publisher from triggering a prompt.
5. **Banners in the foreground:** a `UNUserNotificationCenterDelegate` set at launch returns `[.banner, .list, .sound]`.
6. **UI tests** use `-uiTestNotifications granted|denied` to inject an in-app stub. The system alert cannot be reset by tooling.

## Alternatives considered

- **Ask at first launch:** against HIG; users deny prompts they don't understand.
- **Store the reminder in `UserDefaults`:** it can disagree with the system after the user changes permission in iOS Settings.

## Consequences

- The reminder state is always true to what iOS will deliver.
- There are two small wrapper layers plus a stub.

## How we will check it

- View model tests cover each row of the §5.2 table.
- Scheduler tests check the fixed id, `repeats`, hour and minute only, and that cancel removes the id.
