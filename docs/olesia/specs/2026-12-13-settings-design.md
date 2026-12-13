# Settings screen and daily reminder — design

Owner: Olesia (Member 2) · Date: 2026-12-13 · Status: **Approved by Olesia on 2026-12-13; handed to Member 4 (owner per git roadmap)**, who may change it
Depends on: [Log screen design](2026-12-13-log-screen-design.md) (Today screen, `MoodContainerView`, `SceneDelegate` wiring). This work starts after the Log plan is finished.
Research: [notifications](../research/2026-12-13-notifications-research.md) · Roadmap: [Settings row](../../Mood%20Journal%20roadmap.md)

## 1. Intent

The roadmap lists Settings as a stretch screen: "daily reminder time (local notification), delete all data". Member 1 handed the reminder service to Member 2 on 2026-12-13. Olesia also wants:

- a **jar theme picker**, because the team wants seasonal themes (Member 1 builds winter);
- a **"Load demo data"** button, because the presentation needs believable data and should also work on a real iPhone without Xcode.

The demo itself runs in the Simulator, with a recorded backup video (made with a UI-test script and `simctl recordVideo`, a separate later step).

## 2. Goals, non-goals, anti-goals

**Goals**

1. A daily reminder that can be turned on or off, with a chosen time (default **20:00**), delivered as a local notification. It handles a denied permission gracefully.
2. A jar theme picker. The section is shown only when two or more themes exist.
3. "Load demo data": replace all entries with the presentation data set, after confirmation.
4. "Delete all data": remove all entries, after confirmation.
5. A presentation data set that is richer than Member 1's seeder:
   - every entry has **weather**, so Mood vs weather has data;
   - **5 entries today**, so the jar looks full.
   It is also used by the `-seedDemoData` launch flag.
6. Settings is the **4th tab**.
7. Unit, view and UI tests, plus measured coverage, as in the Log design.

**Non-goals:** an About screen, data export, multiple reminders, actions inside the notification (such as logging from it), custom tags, building the winter theme itself.

**Anti-goals:**
- asking for notification permission at launch;
- a destructive action without confirmation;
- copying system settings into the app;
- UIKit in the view model;
- tests that depend on the real notification center or real time.

## 3. Constraints

- The same rules as the Log screen: MVVM + Combine, one `State` struct, constructor injection, `final` classes, UI in code, Dynamic Type, Dark Mode, VoiceOver, the leak check and the lecture test style.
- `UNUserNotificationCenter` cannot be instantiated in tests, so it sits behind our own protocols. Its completion handlers may run on a background thread, so only value types cross threads and results are delivered on main. `Deferred { Future }` keeps a prompt from firing when a publisher is created (research).
- `CMMotionManager`, `MoodRepository` and the other services come from the Log work and `AppServices` (Member 1).
- Member 1's `DemoDataSeeder` and its tests are not changed.

## 4. Approaches considered

| | Approach | Trade-off | Verdict |
| --- | --- | --- | --- |
| **1** | **`UITableView` (`.insetGrouped`) + `UITableViewDiffableDataSource`, rows built from the view model's state** | Looks like system Settings (HIG); rows animate in and out; classic UIKit; accessibility works by default; visually standard | **Chosen by Olesia** |
| 2 | `UICollectionView` list configuration | Same look, newer API, more boilerplate, no gain for about 6 rows | Rejected |
| 3 | Custom glossy cards | Matches the Log style, but switches, the time picker, VoiceOver and row animations would be hand-made; HIG prefers settings that look like settings | Rejected |

Placement: Olesia chose a **4th tab** over a gear button on Today. It is always visible, at the cost of changing Member 4's tab bar, which extends ADR 009.

## 5. Design

### 5.1 Screen

```
Settings (large title)
REMINDER
  Daily reminder ............ [switch]          settings.reminder.toggle
  Time ...................... 20:00 (compact)   settings.reminder.time      (only when on)
  footer when denied: "Notifications are off for Mood Journal." + row "Open Settings"   settings.openSettings
JAR THEME                                        (only when ≥ 2 themes)
  Classic jar ✓ / Winter tree                    settings.theme.<id>
PRESENTATION
  Load demo data                                 settings.demoData
  footer: "Replaces all entries with 45 days of sample data."
  Delete all data (destructive, red)             settings.deleteAll
Tab: "Settings", SF Symbol "gearshape", id nav.settings
```

- **Confirmations** are action sheets:
  - "Replace all entries with demo data?" → **Replace All Entries** (destructive) / Cancel;
  - "Delete all entries? This can't be undone." → **Delete All Entries** (destructive) / Cancel.
- **While a bulk action runs:** the PRESENTATION rows are disabled and show a spinner.
- **When it finishes,** a footer status reads "Loaded 78 entries." or "All entries deleted." (the actual count). A failure shows `RepositoryError.errorDescription`.
- **Data changes on other tabs:**
  - the jar reacts through its existing repository subscription; bulk changes become `isInitial` (Log ADR 005);
  - History and Insights refresh through the same publisher.

### 5.2 Reminder behaviour

| User action | Authorization | Result |
| --- | --- | --- |
| Turn on | not determined | Request permission. Granted → schedule at the shown time. Refused → switch back off and show the denied footer |
| Turn on | denied | Switch back off and show the denied footer with Open Settings (`UIApplication.openNotificationSettingsURLString`) |
| Turn on | allowed | Schedule |
| Change time while on | allowed | Reschedule; the fixed identifier replaces the old request |
| Turn off | any | Cancel the pending request |
| Screen appears or app returns to foreground | — | Re-read the authorization and the current reminder, because the user may have changed them in iOS Settings |

**Notification:**
- title "How are you feeling?";
- body "Take a moment to log today's mood.";
- identifier `daily-mood-reminder`;
- `UNCalendarNotificationTrigger(dateMatching: DateComponents(hour:minute:), repeats: true)` with only hour and minute.

**Foreground:** `MoodJournalApp` sets `UNUserNotificationCenter.current().delegate` at launch, and the delegate returns `[.banner, .list, .sound]` from `willPresent`. This is a small change to Member 1's app delegate, done with a `nonisolated` completion-handler method.

**Source of truth:** the system's pending requests (`currentReminder()`), not `UserDefaults`.

### 5.3 Components and files

| File | Layer | Responsibility |
| --- | --- | --- |
| `ViewModels/Settings/SettingsViewModel.swift` | VM | `SettingsState` and actions |
| `Services/Reminders/NotificationScheduler.swift` | Service | Protocol + `ReminderAuthorization` (`notDetermined`, `allowed`, `denied`) |
| `Services/Reminders/UserNotificationScheduler.swift` | Service | Real implementation over a `UserNotificationCenterClient` protocol (thin wrapper of `UNUserNotificationCenter`; `UNUserNotificationCenter` conforms via an extension or adapter) |
| `Services/Reminders/StubNotificationScheduler.swift` | Service | In-app stub for UI tests (`-uiTestNotifications granted|denied`), like Member 1's `NoWeatherProvider` |
| `Services/Reminders/ForegroundNotificationPresenter.swift` | Service | `UNUserNotificationCenterDelegate` with `willPresent` |
| `Services/Themes/JarTheme.swift`, `ThemeStore.swift` | Service | `struct JarThemeOption { id, title, makeContainer: () -> MoodContainerView }`; `ThemeStore` protocol (`selectedThemeID` + publisher), backed by `UserDefaults` |
| `Services/DemoData/PresentationDemoData.swift` | Service | Builds the presentation data set from `DemoDataSeeder.makeEntries` (§5.4) |
| `Services/DemoData/DemoDataLoader.swift` | Service | `replaceAll(with:) -> AnyPublisher<Int, RepositoryError>`: `deleteAll()`, then `add` one by one (`flatMap(maxPublishers: .max(1))`); emits the count |
| `Views/Settings/SettingsViewController.swift` | View | Table view, diffable data source, cells (switch, compact `UIDatePicker` time, theme checkmark, action rows), confirmations |
| `Views/Today/TodayViewController.swift` (modify) | View | `setContainer(_ container: MoodContainerView)`: swaps the jar view and calls `setBalls(state.balls)` |
| `App/SceneDelegate.swift`, `App/AppServices.swift` (modify), `App/MoodJournalApp.swift` (modify) | Composition | 4th tab; theme changes → `today.setContainer`; `-seedDemoData` uses `PresentationDemoData`; notification delegate at launch |

### 5.4 Presentation data set

`PresentationDemoData.makeEntries(now:calendar:seed:)`:
1. Start from `DemoDataSeeder.makeEntries(now:calendar:seed:)`, which gives the same 45 days and the same moods.
2. **Today:** add entries until today has **5** in total. Times are spread between 08:00 and `now`, never in the future, with fixed ids `E0000000-0000-0000-0000-00000000000N`. Moods: Good, Okay, Great, Bad, Good in time order, which reads as a believable day. Tags are taken from the seeder's pattern.
3. **Weather on every entry**, deterministic from the seed:
   - the condition is biased by mood, so Mood vs weather shows a pattern: Great and Good lean to clear, Bad and Awful lean to rain or cloudy;
   - temperatures fit December in Kyiv, −6…+4 °C;
   - the moods themselves are not changed.
4. Same inputs → same output (unit-tested).

Stored in the same place as real data, `Application Support/MoodJournal/entries.json`, through the repository: by the button at runtime, or before launch by `-seedDemoData`.

### 5.5 View model contract

```swift
struct SettingsState: Equatable {
    var reminderOn: Bool; var reminderTime: DateComponents   // hour, minute
    var authorization: ReminderAuthorization
    var themes: [ThemeRow]; var selectedThemeID: String; var showsThemes: Bool   // themes.count >= 2
    var isBusy: Bool; var statusMessage: String?; var errorMessage: String?
}
final class SettingsViewModel {
    @Published private(set) var state: SettingsState
    init(scheduler: NotificationScheduler, themeStore: ThemeStore, themes: [ThemeRow],
         demoLoader: DemoDataLoading, demoEntries: @escaping () -> [MoodEntry],
         repository: MoodRepository, foregroundEvents: AnyPublisher<Void, Never>)
    func onAppear(); func setReminder(on: Bool); func setReminderTime(_ time: DateComponents)
    func selectTheme(id: String); func loadDemoData(); func deleteAllData()
}
```

Confirmations live in the view controller. The view model actions run only after confirmation.

## 6. Accessibility

- Rows use system cells, so Dynamic Type and VoiceOver work. The switch row reads "Daily reminder, switch, on".
- The time picker's label is "Reminder time".
- Destructive rows have the `.button` trait and red text, and VoiceOver reads them as buttons.

## 7. Tests

| Kind | Target | Behaviours |
| --- | --- | --- |
| Unit, VM | `SettingsViewModel` with `FakeNotificationScheduler`, `InMemoryThemeStore`, `MockMoodRepository` | each row of the §5.2 table; time change reschedules; foreground refresh; theme section hidden with 1 theme, shown with 2; selecting a theme persists it; load or delete sets busy, then status; failure gives an error and clears busy |
| Unit, service | `UserNotificationScheduler` with a fake center client | fixed identifier, `repeats == true`, only hour and minute, cancel removes that identifier, status mapping |
| Unit, data | `PresentationDemoData` | deterministic; every entry has weather; exactly 5 today, none in the future; unique ids; seeder moods unchanged |
| Unit, loader | `DemoDataLoader` | delete then add in order; count emitted; stops at the first failure |
| View | `SettingsViewController` | time row appears only when on; denied footer; identifiers; confirmations are presented |
| Memory | VM, VC, scheduler | `assertDeallocated` |
| UI | `-uiTestNotifications granted|denied` | turning on with granted shows Time; denied shows the footer; Delete All → the Log jar is empty; Load demo data → the Log latest card exists and the jar has 5 balls |

## 8. Left to the builder

Cell classes and layout, the exact weather distribution and temperatures within the stated ranges, the date-picker minute interval (5 suggested, HIG), status-message wording beyond the examples, file grouping.

## 9. Team

- **Member 4:** the 4th tab is added to the tab bar (extends ADR 009); tell Lena with the ADR 009 message.
- **Member 1:** `-seedDemoData` now uses `PresentationDemoData` (a one-line change in `AppServices`), and the app delegate gets the notification delegate. The seeder is untouched. Tell Alla.
- **Member 1, winter theme:** register a `JarThemeOption` with `id "winter"`. The picker appears automatically.

## 10. Decisions after the design review (builder's calls, for Olesia to check)

1. **Today's demo entries.** `PresentationDemoData` **drops the seeder's entries for today** and writes 5 fresh ones (ids `E0000000-0000-0000-0000-00000000000N`), with moods Good, Okay, Great, Bad, Good in time order. "Seeder moods unchanged" applies to every earlier day.
2. **Before 08:00.** The 5 entries are spread evenly between `startOfDay(now)` and `now`, at `start + k·(now − start)/6` for k = 1…5, never in the future. If the app runs less than about 6 minutes after midnight, they sit 1 second apart. "Exactly 5 today" therefore holds at any hour.
3. **Load demo data does not make balls rain.** `deleteAll()` empties a non-empty jar, which is already an `isInitial` update (Log ADR 005, `JarDiff`). Merging any later inserts into it keeps it initial (Log Task 2 merge rule). So when the user returns to Log, the jar cross-fades to the 5 new balls, the same rule as every bulk change. If the jar was already empty, the 5 inserts are ordinary updates and drop. The Log code needs no change.
4. **Theme registry.** `JarThemes.all: [JarThemeOption]` (in `Services/Themes/JarTheme.swift`) lists the themes. It currently holds only `classic`, and Member 1 adds `winter` there.
   - `SceneDelegate` reads it to build the Settings rows. The view model receives `[ThemeRow]` (id and title only, no UIKit).
   - It also builds the Today container from the selected id, falling back to `classic` for an unknown id.
   - On a change, `TodayViewController.setContainer(_:)` discards the old container, installs the new one, calls `setBalls(state.balls)` (Log ruling: `MoodContainerView.setBalls`), and keeps its own tilt subscription.
5. **`-seedDemoData`.** `AppEnvironment` keeps its default (Member 1's seeder), so Member 1's `AppEnvironmentTests` are unaffected. Only `AppServices.make` passes `PresentationDemoData.makeEntries`, so the app, and the UI tests that launch it, get the richer data. Member 3 is told that `-seedDemoData` gives 5 entries today, all with weather.
6. **Delete all data** removes **entries only**. The reminder and the theme are preferences, not data, and they stay. The row's footer says: "Removes all mood entries. Your reminder and theme stay."
7. **A bulk load that fails halfway** shows the error and leaves what was written. The user can retry. An atomic replace would need a new repository API from Member 1, which is out of scope.
8. **`foregroundEvents`** comes from `UIApplication.willEnterForegroundNotification`. `.provisional` and `.ephemeral` count as `allowed`.
