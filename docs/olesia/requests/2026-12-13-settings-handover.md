# Handover: Settings screen and daily reminder (from Member 2 to Member 4)

Date: 2026-12-13 · From: Olesia (Member 2) · To: Lena (Member 4)

## Why this exists

In the git roadmap, "daily reminder with Settings screen" belongs to **Member 4**. In the chat, Member 1 asked Member 2 to take the reminder, so Member 2 already designed the whole Settings tab. The design is yours to use: **build it as it is, or change anything you think needs changing, and then build it.** Member 2 does not implement Settings, so the work is not done twice.

## What is ready

| Document | What it gives you |
| --- | --- |
| [Settings design](../specs/2026-12-13-settings-design.md) | Screen layout, reminder behaviour table, file list, view model contract, tests, and 8 decisions made after a design review (§10) |
| [ADR 010](../adr/010_settings_tab_and_table_view.md) | 4th tab, `UITableView(.insetGrouped)` with a diffable data source |
| [ADR 011](../adr/011_reminder_permission_in_context.md) | Ask for permission only when the switch is turned on; the system's pending requests are the source of truth; two protocol layers for testing |
| [ADR 012](../adr/012_jar_theme_registry.md) | Jar theme registry (`JarThemes.all`) and `ThemeStore`; the picker shows only when there are 2+ themes |
| [ADR 013](../adr/013_presentation_demo_data.md) | "Load demo data" button + `DemoDataLoader`; the richer data itself is requested from the demo-data owner ([request](2026-12-13-presentation-demo-data.md)) |
| [Implementation plan](../PLAN-settings.md) | Tasks S2–S8: exact interfaces, test names, identifiers, copy text, and 5 edge cases that are easy to miss (Review Focus) |
| [Notifications research](../research/2026-12-13-notifications-research.md) | `UNUserNotificationCenter` facts checked against the iOS SDK: threads, `Deferred { Future }`, statuses, the trigger with hour/minute only, foreground banners, UI-test limits |

## What you can rely on from Member 2 (Log screen)

- `MoodContainerView` (with `apply`, `setTilt`, `setBalls`) and `JarView` — the jar a theme replaces.
- `TodayViewController`. Member 2's Log plan does not include `setContainer(_:)`; it is in the Settings plan's Task S7. Add it, or ask Member 2 to.
- `SceneDelegate.makeTabBarController(services:makeEntryForm:motionManager:)`, which Member 2 changes for the Log tab (ADR 009). Settings adds the 4th tab next to it.
- Test fakes: `SpyHaptics`, `FixedMotionPreferences`, `FakeTiltProvider`, `FakeWeatherProvider`, and the `MockMoodRepository` from Member 1.

## Your decisions to make

- Keep all four sections (Reminder, Jar theme, Presentation, Delete), or drop some, for example the theme picker until a second theme exists.
- 4th tab, or a gear button on Insights or Log.
- Everything else in the design is a proposal. Update the ADRs if you change something, so the work report stays accurate.

## Contact

Questions to Olesia in the team chat. The design history is in `docs/olesia/AGENT_WORKLOG.md`, session 1.
