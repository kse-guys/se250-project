# ADR 009 — Wiring the Log tab in `SceneDelegate`

- Status: **Accepted** by Olesia on 2026-12-13. Member 3 and Member 4 are to be told before merging (Olesia sends the message; see `docs/olesia/COMMITS.md`).
- Related: [ADR 003](003_two_view_models_and_entry_form_factory.md), [design §5.5](../specs/2026-12-13-log-screen-design.md)

## Context

- Member 1 created a temporary `SceneDelegate`. It fetches `AppServices` and discards them (`_ = services`), then builds three placeholder tabs in `static func makeTabBarController()`, which takes no arguments.
- The Log screen needs the services and an `EntryFormFactory`. History needs the same factory for editing.
- Member 4 owns the real shell and may be editing the same file, which risks merge conflicts.

## Decision

1. Change the signature to `makeTabBarController(services:makeEntryForm:makeMoodWeather:motion:motionManager:)`. The final signature, as built:

   ```swift
   static func makeTabBarController(
       services: AppServices,
       makeEntryForm: @escaping EntryFormFactory,
       makeMoodWeather: @escaping MoodWeatherFactory,
       motion: MotionPreferences,
       motionManager: CMMotionManager
   ) -> UITabBarController
   ```

   The factories, one shared `SystemMotionPreferences` and the one `CMMotionManager` are built in `scene(_:willConnectTo:)`. The bar has **four tabs** (Log, History, Insights, Settings), because ADR 014 added Settings and the Insights placeholder that opens Mood & Weather.
2. Replace only the Log tab's placeholder and give Insights its placeholder with the Mood & Weather card (ADR 014). The History and Settings placeholders stay, and the tab id `nav.log` and title "Log" stay.
3. History receives the factory through its initializer, for example `HistoryViewController(viewModel:makeEntryForm:)`.
4. The factory captures services, not view controllers, so it creates no retain cycle.
5. Before merging, Olesia tells Member 4 about the signature change, and whoever merges second resolves the small conflict. Member 4 may later move the wiring into an `AppDependencies` object without touching the screens.

## Alternatives considered

### Wait for Member 4's shell

- **Against:** the Log screen cannot be run or UI-tested until then, which blocks the one-day goal.

### A global or singleton factory

- **Against:** hidden dependencies, harder tests, and it goes against constructor injection (lecture 1_4).

## Consequences

**Good**

- The Log tab works end to end today.
- History gets a stable, explicit way to open the edit form.

**Bad / costs**

- It touches a file another member owns, which needs a message before merging.

## How we will check it

- The UI test launches the app and finds `nav.log` → `today.jar`.
- History's PR uses the injected factory.
