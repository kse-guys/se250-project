# Settings Implementation Plan — prepared by Member 2, handed to Member 4

> **Handed over 2026-12-13:** by the git roadmap, Settings belongs to Member 4 (Lena). See [`requests/2026-12-13-settings-handover.md`](requests/2026-12-13-settings-handover.md). Member 2 does not execute this plan.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. **Nothing is committed by agents** (Olesia commits herself): each task ends with a would-be commit message in its report.

**Goal:** Add the Settings tab: a daily reminder, a jar theme picker, "Load demo data" with richer presentation data, and "Delete all data".

**Architecture:** MVVM + Combine as in the Log work. `SettingsViewModel` publishes one `SettingsState`. Services sit behind protocols:
- `NotificationScheduler` over a `UserNotificationCenterClient`;
- `ThemeStore`;
- `DemoDataLoading`.

The view is an inset-grouped `UITableView` with a diffable data source. Composition happens in `SceneDelegate`.

**Tech Stack:** Swift 5 mode, Xcode 26, iOS 18, MainActor default isolation, UIKit, Combine, UserNotifications, XCTest, XCUITest.

**Spec:** [`specs/2026-12-13-settings-design.md`](specs/2026-12-13-settings-design.md) (sections 5 and 10 are binding) · ADRs [010–013](adr/README.md) · [notifications research](research/2026-12-13-notifications-research.md)

**Precondition:** the Log plan ([`PLAN.md`](PLAN.md)) is complete. This plan uses:
- `MoodContainerView` (including `setBalls(_:)`);
- `JarView`;
- `TodayViewController`;
- `SceneDelegate.makeTabBarController(services:makeEntryForm:motionManager:)`.

## Global Constraints

- Every rule in [`PLAN.md` → Global Constraints](PLAN.md#global-constraints) applies here too: imports, `final`, `[weak self]`, `logDeinit` plus `assertDeallocated`, UI in code, lecture test style, the test command, and the full suite plus `check-memory-rules.sh` before reporting.
- New UIKit/UserNotifications imports are allowed only in `Views/`, `App/`, `Services/Reminders/` and `Services/Themes/`. `ViewModels/Settings/` imports Foundation and Combine only.
- Fixed values:
  - default reminder time **20:00**;
  - notification identifier `daily-mood-reminder`;
  - title **"How are you feeling?"**;
  - body **"Take a moment to log today's mood."**;
  - trigger `UNCalendarNotificationTrigger(dateMatching: DateComponents(hour:minute:), repeats: true)` with only hour and minute;
  - foreground options `[.banner, .list, .sound]`;
  - date picker minute interval 5.
- Presentation data:
  - **exactly 5 entries today**, moods `.good, .okay, .great, .bad, .good` in time order, ids `E0000000-0000-0000-0000-00000000000N` (N = 1…5, oldest first);
  - placed at `start + k·(now − start)/6` for k = 1…5, where `start = startOfDay(now)`, with a 1-second minimum spacing;
  - every entry has weather, at −6…+4 °C;
  - earlier days are the seeder's entries with their moods unchanged.
- Copy:
  - "Notifications are off for Mood Journal." / "Open Settings";
  - "Replace all entries with demo data?" / "Replace All Entries";
  - "Delete all entries? This can't be undone." / "Delete All Entries";
  - delete footer "Removes all mood entries. Your reminder and theme stay.";
  - demo footer "Replaces all entries with 45 days of sample data.";
  - status "Loaded N entries." / "All entries deleted."
- Identifiers: `nav.settings`, `settings.reminder.toggle`, `settings.reminder.time`, `settings.openSettings`, `settings.theme.<id>`, `settings.demoData`, `settings.deleteAll`.
- Launch argument for UI tests: `-uiTestNotifications granted|denied`.
- Member 1's `DemoDataSeeder.swift`, `DemoDataSeederTests.swift` and `AppEnvironment`'s default stay unchanged.

## Review Focus

1. **The user turns notifications off in iOS Settings while the reminder is on, then returns:** the switch shows off and the denied footer appears. Owned by Task S5.
2. **The time zone or DST changes:** the reminder still fires at the chosen local time, so trigger components have no year/day/timeZone. Owned by Task S3.
3. **Load demo data or Delete All tapped again while one is running:** the second tap is ignored. Owned by Task S5.
4. **A saved theme id that no longer exists** (theme removed in a later build): falls back to `classic`. Owned by Task S4.
5. **Load demo data a few minutes after midnight:** still exactly 5 entries today, none in the future. Owned by Task S1.

---

### Task S1: Presentation demo data — NOT BUILT BY MEMBER 2

> **Changed 2026-12-13 (Olesia):** this task is requested from the demo-data owner instead. See [`requests/2026-12-13-presentation-demo-data.md`](requests/2026-12-13-presentation-demo-data.md). Skip it. S2 and S7 use `PresentationDemoData.makeEntries` if it exists, and `DemoDataSeeder.makeEntries` otherwise. The steps below stay only as the acceptance checklist for the owner.

**Files:**
- Create: `MoodJournal/Services/DemoData/PresentationDemoData.swift`
- Test: `MoodJournalTests/PresentationDemoDataTests.swift`

**Interfaces:**
- Consumes: `DemoDataSeeder.makeEntries(now:calendar:seed:)`, `SeededGenerator`, `MoodEntry`, `WeatherSnapshot` (team).
- Produces: `nonisolated enum PresentationDemoData { static let todayCount = 5; static func makeEntries(now: Date = Date(), calendar: Calendar = .current, seed: UInt64 = DemoDataSeeder.defaultSeed) -> [MoodEntry] }`. The result is sorted newest first.
- Weather:
  - the condition is drawn with the seeded generator from a mood-biased table: great/good mostly `.clear`, okay mostly `.cloudy`, bad/awful mostly `.rain` or `.cloudy`, with occasional `.snow` and `.fog`;
  - the temperature is a uniform −6…+4 °C, rounded to 0.1.

- [ ] **Step 1: Write the failing tests** (UTC calendar, `now` = `Fixtures.referenceDate`):
  - `testIsDeterministic`;
  - `testEveryEntryHasWeatherInRange`;
  - `testExactlyFiveEntriesToday`;
  - `testTodayMoodsInTimeOrder`: `[.good, .okay, .great, .bad, .good]`;
  - `testNoEntryInTheFuture`;
  - `testFiveTodayEvenJustAfterMidnight`: `now = startOfDay + 3 min` → 5 today, all `≤ now` (Review Focus 5);
  - `testIdsAreUnique`;
  - `testEarlierDaysKeepSeederMoods`: compare against `DemoDataSeeder.makeEntries` filtered to before today, by id → same mood, date and tags;
  - `testGoodMoodsLeanClear`: among great/good entries `.clear` is the most common condition.
- [ ] **Step 2:** Run `-only-testing:MoodJournalTests/PresentationDemoDataTests`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS. Run the full suite and the memory script.
- [ ] **Step 5:** Report with the would-be commit message `feat(settings): presentation demo data with weather and a full today` (no commit).

### Task S2: Demo data loader

**Files:**
- Create: `MoodJournal/Services/DemoData/DemoDataLoader.swift`
- Test: `MoodJournalTests/DemoDataLoaderTests.swift`

**Interfaces:**
- Consumes: `MoodRepository` (team).
- Produces:
  - `protocol DemoDataLoading: AnyObject { func replaceAll(with entries: [MoodEntry]) -> AnyPublisher<Int, RepositoryError> }`;
  - `final class DemoDataLoader: DemoDataLoading { init(repository: MoodRepository) }` runs `deleteAll()`, then `add` each entry sequentially (`flatMap(maxPublishers: .max(1))`, oldest first), and emits the number added once, then finishes. It stops at the first failure and forwards that error.
- [ ] **Step 1: Write the failing tests** (`MockMoodRepository`):
  - `testDeletesThenAddsAllInOrder`: `deleteAllCount == 1`, `added.map(\.id)` is in input order (oldest first);
  - `testEmitsCount`;
  - `testStopsAtFirstFailure`: `nextResult` fails after the delete. Since the mock answers every call with `nextResult`, set the failure before calling and assert an error and that `added.count <= 1`;
  - `testDeleteFailureAddsNothing`;
  - `testLoaderIsDeallocated`.
- [ ] **Step 2:** Run `-only-testing:MoodJournalTests/DemoDataLoaderTests`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(settings): demo data loader over the repository API`.

### Task S3: Reminder services

**Files:**
- Create: `MoodJournal/Services/Reminders/NotificationScheduler.swift`, `UserNotificationScheduler.swift`, `StubNotificationScheduler.swift`, `ForegroundNotificationPresenter.swift`
- Create (tests): `MoodJournalTests/Fakes/FakeUserNotificationCenter.swift`
- Test: `MoodJournalTests/UserNotificationSchedulerTests.swift`

**Interfaces:**
- Produces:
```swift
enum ReminderAuthorization: Equatable { case notDetermined, allowed, denied }
protocol NotificationScheduler: AnyObject {
    func authorizationStatus() -> AnyPublisher<ReminderAuthorization, Never>
    func requestAuthorization() -> AnyPublisher<Bool, Never>
    func currentReminder() -> AnyPublisher<DateComponents?, Never>      // hour + minute, or nil
    func scheduleDailyReminder(at time: DateComponents) -> AnyPublisher<Void, Error>
    func cancelDailyReminder()
}
protocol UserNotificationCenterClient: AnyObject {      // value types only cross threads
    func authorizationStatus(_ done: @escaping @Sendable (UNAuthorizationStatus) -> Void)
    func requestAuthorization(_ done: @escaping @Sendable (Bool) -> Void)
    func add(_ request: UNNotificationRequest, _ done: @escaping @Sendable (Error?) -> Void)
    func pendingReminderTime(identifier: String, _ done: @escaping @Sendable (DateComponents?) -> Void)
    func removePending(identifiers: [String])
}
extension UNUserNotificationCenter: UserNotificationCenterClient   // or a small adapter class if conformance fights isolation
final class UserNotificationScheduler: NotificationScheduler { static let identifier = "daily-mood-reminder"; init(center: UserNotificationCenterClient) }
final class StubNotificationScheduler: NotificationScheduler { init(granted: Bool) }   // in-app, for -uiTestNotifications
final class ForegroundNotificationPresenter: NSObject, UNUserNotificationCenterDelegate   // nonisolated willPresent(completionHandler:) → [.banner, .list, .sound]
```
- Rules:
  - Every publisher is `Deferred { Future { … } }` and is delivered on main with `.receive(on: DispatchQueue.main)`. This is allowed here: these are not repository publishers.
  - Status mapping: `.authorized`, `.provisional` and `.ephemeral` → `.allowed`; `.denied` → `.denied`; `.notDetermined` → `.notDetermined`.
  - Authorization options: `[.alert, .sound]`.
- [ ] **Step 1: Write the failing tests.** `FakeUserNotificationCenter` records requests and removed ids and returns configured values synchronously.
  - `testScheduleUsesFixedIdentifierAndRepeats`;
  - `testTriggerHasOnlyHourAndMinute`: the trigger's `dateComponents` has hour 20 and minute 0, and `year`, `day` and `timeZone` are nil (Review Focus 2);
  - `testContentCopy`: the title and body are exact;
  - `testRescheduleReplacesSameIdentifier`;
  - `testCancelRemovesIdentifier`;
  - `testStatusMapping` (all five statuses);
  - `testCurrentReminderReadsPendingTime`;
  - `testAddErrorIsForwarded`;
  - `testStubGrantedAndDenied`;
  - `testForegroundPresenterReturnsBannerListSound`.
- [ ] **Step 2:** Run `-only-testing:MoodJournalTests/UserNotificationSchedulerTests`. Expected: FAIL.
- [ ] **Step 3:** Implement. The `UNUserNotificationCenter` adapter extracts `hour` and `minute` inside the pending-requests callback (research §3).
- [ ] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(settings): daily reminder services over UserNotifications`.

### Task S4: Jar themes and theme store

**Files:**
- Create: `MoodJournal/Services/Themes/JarTheme.swift`, `ThemeStore.swift`
- Test: `MoodJournalTests/ThemeStoreTests.swift`

**Interfaces:**
- Consumes: `MoodContainerView`, `JarView` (Log Task 6).
- Produces:
```swift
struct JarThemeOption { let id: String; let title: String; let makeContainer: () -> MoodContainerView }
enum JarThemes { static let classicID = "classic"; static var all: [JarThemeOption]   // [classic: "Classic jar" → JarView()]
                 static func option(id: String) -> JarThemeOption }               // unknown id → classic
struct ThemeRow: Equatable { let id: String; let title: String }                  // Foundation only; file ViewModels/Settings/ThemeRow.swift (see below)
protocol ThemeStore: AnyObject { var selectedThemeID: String { get set }; var changes: AnyPublisher<String, Never> { get } }
final class UserDefaultsThemeStore: ThemeStore { init(defaults: UserDefaults = .standard, key: String = "jarThemeID") }
```
- `ThemeRow` lives in its own file `MoodJournal/ViewModels/Settings/ThemeRow.swift` (Foundation only), so the view model has no UIKit dependency.
- [ ] **Step 1: Write the failing tests** (a `UserDefaults(suiteName: UUID().uuidString)!` per test):
  - `testDefaultIsClassic`;
  - `testSelectionPersistsAcrossInstances`;
  - `testChangesEmitsNewID`;
  - `testUnknownIDFallsBackToClassic`: `JarThemes.option(id: "removed").id == "classic"` (Review Focus 4);
  - `testClassicMakesJarView`.
- [ ] **Step 2:** Run `-only-testing:MoodJournalTests/ThemeStoreTests`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(settings): jar theme registry and persisted selection`.

### Task S5: SettingsViewModel

**Files:**
- Create: `MoodJournal/ViewModels/Settings/SettingsViewModel.swift`
- Create (tests): `MoodJournalTests/Fakes/SettingsFakes.swift` (`FakeNotificationScheduler`, `InMemoryThemeStore`, `FakeDemoDataLoader`)
- Test: `MoodJournalTests/SettingsViewModelTests.swift`

**Interfaces:**
- Consumes: S2 `DemoDataLoading`, S3 `NotificationScheduler` + `ReminderAuthorization`, S4 `ThemeStore` + `ThemeRow`, team `MoodRepository`.
- Produces: `SettingsState` and `SettingsViewModel` exactly as spec §5.5, with:
  - `themes: [ThemeRow]`;
  - `showsThemes = themes.count >= 2`;
  - initial `reminderTime = DateComponents(hour: 20, minute: 0)`;
  - `statusMessage` text from the Global Constraints.
- Rules:
  - `onAppear()` and each `foregroundEvents` emission re-read the status and the current reminder. `reminderOn` = the current reminder is non-nil and the status is `.allowed`; the time is taken from the reminder when present.
  - §5.2 table:
    - on + `.notDetermined` → request: granted → schedule; refused → off + `.denied`;
    - on + `.denied` → stays off;
    - on + `.allowed` → schedule;
    - off → cancel;
    - a time change while on → reschedule.
  - A scheduling error sets `errorMessage` and turns the switch off.
  - `loadDemoData()` and `deleteAllData()` are ignored while `isBusy`. Busy is set before the call. Success sets `statusMessage`; failure sets `errorMessage`. Busy clears in both cases.
- [ ] **Step 1: Write the failing tests:**
  - `testInitialStateDefaultsTo2000Off`;
  - `testOnAppearReflectsExistingReminder`;
  - `testTurnOnWhenNotDeterminedAndGrantedSchedules`;
  - `testTurnOnWhenNotDeterminedAndRefusedStaysOffDenied`;
  - `testTurnOnWhenDeniedStaysOffWithoutRequest`;
  - `testTurnOnWhenAllowedSchedules`;
  - `testTurnOffCancels`;
  - `testTimeChangeWhileOnReschedules`;
  - `testTimeChangeWhileOffDoesNotSchedule`;
  - `testScheduleErrorShowsMessageAndTurnsOff`;
  - `testForegroundAfterPermissionRevokedShowsOffDenied` (Review Focus 1);
  - `testThemesHiddenWithOneThemeShownWithTwo`;
  - `testSelectThemePersists`;
  - `testLoadDemoDataSetsBusyThenStatus`;
  - `testDeleteAllSetsStatus`;
  - `testSecondBulkActionWhileBusyIsIgnored` (Review Focus 3);
  - `testBulkFailureShowsErrorAndClearsBusy`;
  - `testViewModelIsDeallocated`.
- [ ] **Step 2:** Run `-only-testing:MoodJournalTests/SettingsViewModelTests`. Expected: FAIL.
- [ ] **Step 3:** Implement. All sinks use `[weak self]`.
- [ ] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(settings): SettingsViewModel`.

### Task S6: SettingsViewController

**Files:**
- Create: `MoodJournal/Views/Settings/SettingsViewController.swift`, plus `Views/Settings/SettingsCells.swift` (switch, time and action cells) if the view controller would exceed about 250 lines
- Test: `MoodJournalTests/SettingsViewControllerTests.swift`

**Interfaces:**
- Consumes: S5 `SettingsViewModel`; `HapticsPlaying` (Log Task 5).
- Produces: `final class SettingsViewController: UIViewController` with `init(viewModel: SettingsViewModel, openURL: @escaping (URL) -> Void)`. `openURL` is `UIApplication.shared.open` in the app and a spy in tests.
- Behaviour:
  - Large title "Settings".
  - `UITableView(style: .insetGrouped)` with a diffable data source. Sections: Reminder, Jar theme (when `showsThemes`), Presentation.
  - Footers per spec §5.1 and the Global Constraints copy.
  - The time row is a compact `UIDatePicker` (`.time`, minute interval 5) with accessibility label "Reminder time".
  - Destructive rows show action-sheet confirmations, with a `sourceView` set for iPad. The view model action is called only on the destructive choice.
  - The Presentation rows are disabled while busy, with a spinner as the accessory.
  - `viewWillAppear` → `onAppear()`.
- [ ] **Step 1: Write the failing tests:**
  - `testTimeRowOnlyWhenReminderOn`;
  - `testDeniedFooterAndOpenSettingsRow`: tapping it calls `openURL` with `openNotificationSettingsURLString`;
  - `testThemeSectionHiddenWithOneTheme`;
  - `testDeleteAllPresentsConfirmationAndDoesNotDeleteYet`;
  - `testConfirmingDeleteCallsViewModel`: invoke the alert action handler via `UIAlertController.actions` and the test helper;
  - `testIdentifiersPresent`;
  - `testViewControllerIsDeallocated`.
- [ ] **Step 2:** Run `-only-testing:MoodJournalTests/SettingsViewControllerTests`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(settings): Settings screen`.

### Task S7: Wiring, theme switching and UI tests

**Files:**
- Modify:
  - `MoodJournal/App/SceneDelegate.swift`: the 4th tab, the theme container and the `-uiTestNotifications` stub (the `AppServices` / `-seedDemoData` change belongs to the demo-data owner, see S1);
  - `MoodJournal/App/MoodJournalApp.swift`: owns a `ForegroundNotificationPresenter` and sets `UNUserNotificationCenter.current().delegate` in `application(_:didFinishLaunchingWithOptions:)`;
  - `MoodJournal/Views/Today/TodayViewController.swift`: add `func setContainer(_ container: MoodContainerView)`.
- Test: `MoodJournalTests/TodayViewControllerTests.swift` (extend), `MoodJournalUITests/SettingsUITests.swift`

**Interfaces:**
- `setContainer`: removes the old container view, installs the new one in the same place, calls `setBalls(viewModel.state.balls)`, and routes tilt and `jarUpdates` to the new container.
- `SceneDelegate`:
  - subscribes to `themeStore.changes` and calls `today.setContainer(JarThemes.option(id:).makeContainer())`;
  - builds `ThemeRow`s from `JarThemes.all`;
  - `foregroundEvents` = `NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)` mapped to `Void`;
  - `-uiTestNotifications granted|denied` → `StubNotificationScheduler(granted:)`, otherwise `UserNotificationScheduler(center: .current())`.
- [ ] **Step 1: Write the failing tests:**
  - `TodayViewControllerTests.testSetContainerReplacesViewAndPlacesCurrentBalls` (with a `SpyContainer` from Log Task 9);
  - the UI tests (`MoodJournalUITestCase`; add `-uiTestNotifications` via `app.launchArguments` in a helper in `SettingsUITests`):
    - `testSettingsTabOpens`;
    - `testTurningReminderOnWithPermissionShowsTime` (granted);
    - `testTurningReminderOnWhenDeniedShowsFooter` (denied);
    - `testDeleteAllEmptiesLog`: launch with `seed: true`, Settings → Delete all data → confirm → Log tab → `today.latest` label contains "Tap a mood";
    - `testLoadDemoDataFillsLog`: from reset, Load demo data → confirm → Log → `today.jar` label contains "5 entries".
- [ ] **Step 2:** Run `-only-testing:MoodJournalTests/TodayViewControllerTests -only-testing:MoodJournalUITests/SettingsUITests`. Expected: FAIL.
- [ ] **Step 3:** Implement the four modifications.
- [ ] **Step 4:** Run them, plus `AppShellUITests` (update it for 4 tabs, adding `nav.settings`) and `LogMoodUITests`. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(settings): wire Settings tab, theme switching, demo data flag and notification delegate`.

### Task S8: Coverage, leak check and docs

**Files:**
- Modify: `docs/olesia/COVERAGE.md` (add the Settings rows), `docs/koalla05/LEAK_CHECK.md` (Member 2 row: add Settings), `docs/olesia/AGENT_WORKLOG.md`, `docs/WORK_DISTRIBUTION.md` (row 10 → 🟡/✅ as appropriate), `docs/olesia/PLAN-settings.md` (ticks)

- [ ] **Step 1:** Run the full suite with coverage (the command from `PLAN.md` Task 12), then `xccov` filtered to the S1–S7 files. Targets: view models and services ≥ 90 %, views ≥ 60 %. Add behaviour tests for any file below target.
- [ ] **Step 2: Memory Graph check.** Open Settings, toggle the reminder, load demo data, switch tabs 5 times. Check that no extra `SettingsViewController` or `SettingsViewModel` instances remain.
- [ ] **Step 3:** Update the docs listed above. Prepare the messages for Alla and Lena:
  - Lena: the 4th tab (extends ADR 009);
  - Alla: the `AppServices` change, the app delegate, and registering the winter theme in `JarThemes.all`.
- [ ] **Step 4:** Report with `docs(settings): coverage, leak check and worklog`.
