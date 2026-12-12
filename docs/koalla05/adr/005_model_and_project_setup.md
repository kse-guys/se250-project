# ADR 005 — Model shape and project setup

- Status: Accepted (Member 1, 2026-12-12)

## Context

`MoodEntry` is the first file merged at kickoff, and all four members depend on it. Changing it later breaks everyone, so it has to be right in the first hour.

## Decisions

### 1. Enums for mood and tags

```swift
enum MoodLevel: Int, CaseIterable, Codable { case awful = 1, bad, okay, good, great }  // + emoji, title
enum MoodTag: String, CaseIterable, Codable { case sleep, work, sport, friends, study }

struct MoodEntry: Identifiable, Codable, Hashable {
    let id: UUID
    var date: Date
    var mood: MoodLevel
    var tags: Set<MoodTag>
    var note: String
    var weather: WeatherSnapshot?   // stretch goal; absent in JSON is fine
}
```

- **Why not `Int` + `[String]`?** An invalid mood (0, 7) or a typo in a tag (`"spor"`) would compile and reach the file. Each view model would have to validate input itself, which means more code and more tests.
- **Why not custom `String` tags?** Custom tags are not in the MVP. They would need a tag-management UI and validation. A `String` raw value keeps the JSON readable, so switching to custom tags later would not need a data migration.
- **Colors are not in the model.** `UIColor` would pull UIKit into the model layer and break the ADR 001 rule. The View layer adds `extension MoodLevel { var color: UIColor }`.
- **Why `Hashable`?** Member 3's diffable data source needs it. Its item identifier should be `MoodEntry.ID`, so editing a note reloads the existing cell instead of deleting it and inserting a new one.

### 2. Several entries per day

`date` is an absolute moment in time. "Which day" is always worked out with an injected `Calendar` (default `.current`), never by string formatting. This applies to the seeder and, as a suggestion to Member 4, to `InsightsCalculator`.

The roadmap says "once or more a day". Insights averages by calendar day, and the streak counts consecutive days with at least one entry. Allowing only one entry per day would mean replace-on-save logic and a confusing edit flow.

### 3. Optional `weather` now; service only if ahead

Adding an optional field costs nothing and needs no schema bump later ([ADR 002](002_json_file_persistence.md)). Building `WeatherService` early would compete with the repository, which blocks everyone.

### 4. Folders in the app target, not a Swift package

`Model/`, `Services/`, `ViewModels/` and `Views/` are groups in one app target, and tests use `@testable import`.

- A local Swift package (`MoodCore`) would make the compiler enforce "no UIKit below Views", which is a nice architecture point.
- We know how to do this: HW5 enforced module boundaries with `Package.swift` dependencies.
- We still rejected it because it adds about 30 minutes of setup, and package and scheme setup causes extra conflicts in the first four-way merge. We enforce the rule in code review instead.

### 5. iOS 18 minimum (revised in session 2)

*First decided as iOS 16, then changed after reviewing our earlier coursework.*

Every course project (HW3, HW4) uses Xcode 26, iOS 18 and the iPhone 17 simulator, and iOS 18 is the Xcode 26 template default. Matching it means:

- no build setting to change at kickoff;
- reviewers run the app on the setup they already use;
- every API we need is available: diffable data sources, `UIContentConfiguration`, `UICalendarView`, sheet detents.

It runs on iPhone XS/XR and newer. **Rejected, iOS 16:** it only adds support for very old phones, and the setting differs from the template.

See [ADR 006](006_mainactor_default_and_nonisolated_data_layer.md) for the Xcode 26 actor isolation default that comes with this setup.

### 6. Demo data and clean state through `AppEnvironment` launch flags

Following the `AppEnvironment` pattern from HW4 (Catinder), one small struct reads the launch arguments, and `SceneDelegate` asks it what to do before showing any screen:

```swift
nonisolated struct AppEnvironment {
    let shouldSeedDemoData: Bool   // -seedDemoData
    let shouldResetData: Bool      // -resetData
    init(arguments: [String] = ProcessInfo.processInfo.arguments) { … }
}
```

- **Order matters:** the repository reads the file in its `init` ([ADR 004](004_repository_api.md)), so `SceneDelegate` applies both flags to the file **synchronously, before creating the repository**:
  - `FileMoodRepository.removeStore(in:)` for reset;
  - `DemoDataSeeder.writeStore(in:)` for seeding, as one file write instead of 100+ async `add` calls that would race the first screen.
- `-resetData` deletes the entries file, so every UI test starts from an empty store. It only runs when the flag is passed, never just because the app relaunched (the same rule as HW4's `CATINDER_RESET`).
- `-seedDemoData` replaces the store with about 45 days of entries from `DemoDataSeeder`. The seeder uses a fixed-seed random generator, an injected clock, an injected `Calendar` (so tests near midnight or a DST change are stable) and **fixed UUIDs** (as in HW3's `StudentSeedData`), so UI tests can find rows by stable identifiers.
- Both flags together (reset, then seed) give a known state for demo-driven UI tests.
- **Every UI test uses the real file repository**, plus `-resetData`. `InMemoryMoodRepository` is only for building screens before the file repository exists.
- `AppEnvironment` takes the arguments array in `init`, so unit tests check the parsing without launching the app.

Dates are always relative to "today", so the demo never shows a stale streak. Nothing extra ships to users.

- **Hidden debug button:** rejected because it needs the Settings screen, which is a stretch goal.
- **Bundled JSON file:** rejected because fixed dates go stale and the streak would show 0 on presentation day.

### 7. One window, one store (added after the code review, session 9)

The Xcode template allows several windows (iPad), and each window's `SceneDelegate` created its own `FileMoodRepository`. Two repositories hold separate copies of the entries, so a save in one window would overwrite the other's newer entries. Launch flags would also run once per window and could reset a live store.

**Decided by Alla: both fixes.**

- `AppServices` (the repository and the weather provider) is created **once per app process**, lazily, in the app delegate. Every scene reuses it.
- Multiple windows are switched off: `Config/MoodJournal-Info.plist` sets `UIApplicationSupportsMultipleScenes = false`.
  - It is kept outside the synchronized `MoodJournal/` folder, so it is not copied as a resource.
  - It is merged with the generated keys.
  - The `INFOPLIST_KEY_…` build setting had no effect on the generated manifest; this was checked in the built `Info.plist`.

