# Plan — Member 1 (data layer)

Owner: Alla (`koalla05`) · Project: Mood Journal (UIKit, MVVM) · Source: [Mood Journal roadmap](../Mood%20Journal%20roadmap.md)

## Scope

I own everything below the view models: the model, persistence, the Combine stream every screen reads from, demo data, plus two team-wide jobs (leak check and work report).

**In scope**

- `MoodEntry` and its value types (`MoodLevel`, `MoodTag`, `WeatherSnapshot`)
- `MoodRepository` protocol, the JSON file implementation, and an in-memory implementation the other screens build against until the file repository is ready
- File I/O on a private serial `DispatchQueue`; entries published through Combine on the main queue
- Recovery from a corrupt or unreadable file
- Demo data seeder triggered by the `-seedDemoData` launch argument
- `AppEnvironment` launch flags (`-seedDemoData`, `-resetData`)
- Repository, model and `AppEnvironment` unit tests, plus the relaunch persistence UI test
- Shared team tooling, proposed at kickoff: GitHub Actions CI and the UI test base class
- App-wide leak check and the team work-distribution report

**Out of scope (owned by others)**

- Screens and their view models (Members 2–4)
- `AppDependencies` / `SceneDelegate` wiring (Member 4); I hand over a ready-to-inject repository
- `InsightsCalculator` (Member 4); it consumes my `[MoodEntry]`

**Stretch (built ahead of schedule, [ADR 007](adr/007_weather_stretch_goal.md))**

- ✅ Weather for new entries: device location (CoreLocation, one reduced-accuracy reading) → Open-Meteo via `URLSession.dataTaskPublisher` → `WeatherSnapshot`, with a 5 s timeout; any failure means "save without weather"
- The Log view model (Member 2) calls `CurrentWeatherProviding.currentWeather()` when saving; the provider is ready in `SceneDelegate.weatherProvider`

## Decisions

Each decision has an ADR with the alternatives and why we rejected them.

| # | Decision | ADR |
| --- | --- | --- |
| 1 | MVVM + Combine, not MVP or MVC | [001](adr/001_mvvm_over_mvp_and_mvc.md) |
| 2 | JSON file via `Codable` (default date encoding); back up a corrupt file, refuse writes on an unreadable one | [002](adr/002_json_file_persistence.md) |
| 3 | GCD serial queue for I/O, Combine for delivery | [003](adr/003_gcd_serial_queue_and_combine.md) |
| 4 | Repository API (proposed to the team): `@MainActor` protocol, load in `init`, eager actions, list updates before success | [004](adr/004_repository_api.md) |
| 5 | Model: enums for mood and tags, several entries per day, optional weather, folders in the app target, iOS 18, `AppEnvironment` launch flags | [005](adr/005_model_and_project_setup.md) |
| 6 | Keep Xcode 26's default MainActor isolation; mark Model and `FileMoodRepository` `nonisolated` | [006](adr/006_mainactor_default_and_nonisolated_data_layer.md) |
| 7 | Weather: device location, Open-Meteo, Log view model asks a never-failing provider; `-disableWeather` for UI tests | [007](adr/007_weather_stretch_goal.md) |

## Module responsibilities

All paths are inside the app target. Nothing here imports UIKit.

| File | Responsibility |
| --- | --- |
| `Model/MoodEntry.swift` | `struct MoodEntry: Identifiable, Codable, Hashable` with `id`, `date`, `mood`, `tags`, `note`, `weather?` |
| `Model/MoodLevel.swift` | `enum MoodLevel: Int, CaseIterable, Codable` (1–5) with `emoji` and `title`. Colors live in the View layer. |
| `Model/MoodTag.swift` | `enum MoodTag: String, CaseIterable, Codable` — sleep, work, sport, friends, study |
| `Model/WeatherSnapshot.swift` | `condition` + `temperatureC`; only filled if the stretch goal is built |
| `Services/MoodRepository.swift` | `@MainActor` protocol, `RepositoryError` (+ `LocalizedError` messages), `LoadOutcome` |
| `Services/FileMoodRepository.swift` | JSON file store: reads the file in `init`, serial queue, folder creation, atomic writes, corrupt-file backup; static `removeStore(in:)` for reset |
| `Services/InMemoryMoodRepository.swift` | Same protocol, no disk, **same timing** as the file version (main-queue async; list first, then success). Only for building screens before the file repository exists; the roadmap's kickoff "mock" is this type. |
| `MoodJournalTests/MockMoodRepository.swift` | Test-only double for view model tests: records calls, returns configured success or failure synchronously |
| `Services/DemoDataSeeder.swift` | ~45 days of entries from a fixed-seed generator, an injected clock and `Calendar`, and fixed UUIDs; `writeStore(in:)` writes them in one go before the repository is created |
| `Services/StoredEntries.swift` | File envelope `{ schemaVersion, entries }` |
| `Model/Coordinate.swift` | Latitude/longitude, rounded to about 1 km before leaving the device |
| `Services/Weather/WeatherService.swift` | `WeatherService` protocol, `OpenMeteoWeatherService` (request URL, status check, decoding, WMO code → condition) |
| `Services/Weather/LocationProvider.swift` | `LocationProviding`, `CoreLocationProvider` (permission, one reading, shared result for concurrent requests) |
| `Services/Weather/CurrentWeatherProvider.swift` | Location → weather pipeline with a timeout, never fails; `NoWeatherProvider` |
| `App/AppServices.swift` | Repository and weather provider created **once per app process** (app delegate), shared by every scene |
| `Config/MoodJournal-Info.plist` | Turns multiple windows off; merged with the generated Info.plist |
| `App/AppEnvironment.swift` | Parses `-seedDemoData`, `-resetData` and `-disableWeather` from an injected arguments array. Member 4's `SceneDelegate` calls it before building the first screen. |
| `MoodJournalUITests/PersistenceUITests.swift` | Relaunch test: an entry survives terminate and relaunch, a deleted one stays deleted, `-resetData` clears everything |
| `MoodJournalUITests/MoodJournalUITestCase.swift` | Shared base class for all UI tests (from HW4's `CatinderUITestCase`): launch helper, `element(app, id)`, 20 s predicate waits |
| `App/Lifecycle.swift` | `Lifecycle.logDeinit(self)`: debug-only deinit logging for the leak check |
| `MoodJournalTests/LeakChecking.swift` | `assertDeallocated` test helper for every view model and pushed or presented view controller |
| `scripts/check-memory-rules.sh` | Fails CI on `assign(to:on: self)` |
| `.github/workflows/tests.yml` | CI from HW4: macos-15, Xcode 26.3, `xcodebuild … -enableCodeCoverage YES -parallel-testing-enabled NO test`, then prints the `xcrun xccov view --report` total on every PR and on manual runs; pinned to the newest iPhone 17 simulator; uploads the `.xcresult` when a run fails |

Model, repository, envelope, seeder and `AppEnvironment` types, and their extensions, are `nonisolated`. Everything UI-facing stays MainActor. Test classes are marked `@MainActor` because test targets do not get the default isolation ([ADR 006](adr/006_mainactor_default_and_nonisolated_data_layer.md)).

Contract the other members code against: [ADR 004](adr/004_repository_api.md#decision).

## Milestones

1. ✅ **Prepare shared tooling.** CI workflow, UI test base class and the accessibility-ID convention, ready to propose to the team.
   *Done when:* the files are ready to paste into the new repository.
2. ✅ **Kickoff foundation.** *(The Xcode project shell was also created by Member 1, with the team's agreement, because none existed yet.)* Merge the model, the protocol and the in-memory repository; CI running; UI test base class merged.
   *Done when:* Members 2–4 can build their screens against `InMemoryMoodRepository`, coverage is on in the scheme, and the first PR shows a CI result.
3. ✅ **`FileMoodRepository` basics.** Load, add, update and delete, with tests.
   *Done when:* repository tests pass using a temporary folder.
4. ✅ **`FileMoodRepository` robustness.** Corrupt-file recovery, main-queue delivery, persistence across instances, with tests.
   *Done when:* every repository test in the [acceptance list](#acceptance-checks) passes.
5. ✅ **Demo data and launch flags.** `DemoDataSeeder` and `AppEnvironment` (`-seedDemoData`, `-resetData`) with their tests; help the others get ready to integrate.
   *Done when:* launching with the flag shows ~45 days of data in History.
6. **Integration (with the team).** Swap the in-memory repository for the file repository in `AppDependencies`.
   *Done when:* a logged mood appears in History and Insights and survives an app relaunch; Member 4's composition root shows the one-time alert for `.recoveredFromCorruptFile`.
7. **Persistence UI test.** `PersistenceUITests` (relaunch scenarios).
   *Done when:* it passes locally and on CI.
8. **Fixes and stretch.** Bug fixes from integration. *(The weather stretch is already built; see [ADR 007](adr/007_weather_stretch_goal.md).)*
   *Done when:* the feature freeze is reached with no open data-layer bugs.
9. **Leak check across all screens.** Add a deallocation unit test for every view model, using a shared `assertDeallocated` helper I provide; run Memory Graph on pushed and presented screens; search the code for `assign(to:on: self)`.
   *Toolkit ready:* `assertDeallocated` (proven to catch a real Combine cycle), `Lifecycle.logDeinit`, `scripts/check-memory-rules.sh` (run in CI), and the step-by-step [LEAK_CHECK.md](LEAK_CHECK.md) with a results table. The data-layer rows are done.
   *Done when:* every view model's deallocation test passes, `deinit` logs fire for pushed and presented screens (tab roots live as long as the app), Memory Graph shows no leaks, and a screenshot is saved for the slides.
10. **Presentation and report.** 2–3 slides on the data layer; compile the work report.
    *Done when:* the report lists, for each member, owned areas, PR and commit links, tests written and commit statistics. We give evidence only, with no percentages, and the instructor judges the proportions.

## Acceptance checks

**Repository unit tests** (`FileMoodRepositoryTests`, each with its own temporary folder)

- [x] No file → `loadOutcomePublisher` emits `.loaded(count: 0)`, then `entriesPublisher` emits `[]`. Nothing is emitted before the load finishes.
- [x] **`add` right after `init`, with an existing file → the earlier entries are kept** (load runs before any save)
- [x] Folder does not exist yet → it is created on the first write
- [x] `add` then reload in a **new** repository instance → entry is there (data really reaches disk)
- [x] Entries are published newest first; two entries in the same second are ordered by `id`, so the order is stable
- [x] After a successful `add`, the new list arrives **before** the success value
- [x] An `add` that nobody subscribes to is still saved (eager actions)
- [x] `update` changes the stored entry; `update` with an unknown id → `.notFound`
- [x] `delete` removes only that entry; `deleteAll` empties the file
- [x] Publisher values arrive on the main thread
- [x] Corrupt file (invalid JSON) → renamed to `entries.corrupt-<timestamp>.json`, repo starts empty, outcome `.recoveredFromCorruptFile`
- [x] Unreadable path (the entries file path is a folder) → file left untouched, outcome `.readFailed`, every write fails with `.readFailed`
- [x] Failed write (the folder URL points at an existing regular file, so no permission tricks are needed) → `.writeFailed`, in-memory state **unchanged**
- [x] 50 `add` calls in a row without waiting → all 50 stored (serial queue keeps them in order)
- [x] Adding the same id twice stores it once and both calls succeed (review fix)
- [x] A newer-version file whose entries cannot be decoded is kept, not moved aside (review fix)
- [x] A second corrupt file in the same second gets its own backup (review fix)
- [x] Demo streak holds when the app is opened just after midnight (review fix)
- [x] Mock repository can echo successful writes to its list (review fix)
- [x] One `AppServices` per app process; multiple windows off (review fix)
- [x] Weather permission can be asked before the first save (`requestPermissionIfNeeded`) (review fix)
- [x] A failing action leaves the entries unchanged: snapshot before, `XCTAssertEqual` after (the "without mutation" pattern from HW3 and HW5)
- [x] A released repository, after its load has finished, is deallocated (weak reference is `nil`); this also guards against the HW4 Xcode 26.3 deallocation crash

**`AppEnvironment` tests**

- [x] No flags → neither seed nor reset; each flag alone; both flags; unknown flags ignored

**UI tests** (`PersistenceUITests`, owned by me)

- [ ] Log a mood → terminate → relaunch without `-resetData` → entry is in History
- [ ] Delete it → relaunch → it stays deleted
- [ ] Relaunch with `-resetData` → History is empty

**Model tests**

- [x] `MoodEntry` with `Date()`, including fractions of a second, round-trips through the encoder and decoder exactly, also when encoded on a background queue ([ADR 006](adr/006_mainactor_default_and_nonisolated_data_layer.md))
- [x] JSON without a `weather` key still decodes
- [x] `MoodLevel` has raw values 1…5 and every case has an emoji

**Seeder tests**

- [x] Same seed, clock and calendar → identical entries; all dates within the last 45 days of the injected clock (no flakes at midnight)
- [x] `writeStore(in:)` followed by a new `FileMoodRepository` → the repository loads exactly the seeded entries

**Weather tests** (stretch)

- [x] Request URL uses HTTPS, rounded coordinates and asks only for current temperature and weather code
- [x] A real Open-Meteo response decodes; HTTP 400 → `.badStatus`; bad JSON → `.decoding`; offline → `.network`
- [x] Every WMO code group maps to the right condition
- [x] Location: granted → one reading; undecided → asks, then continues; denied → `.denied`; concurrent requests share one reading; provider is deallocated when released
- [x] Provider: success on main; denied, failure or timeout → `nil`; denied location never calls the network
- [x] `-disableWeather` gives `NoWeatherProvider`; UI tests always pass it

**Team-level**

- [x] No file in `Model/` or `Services/` imports UIKit
- [x] No actor isolation warnings in `Model/` or `Services/`
- [ ] CI green on the PR into `dev`
- [ ] Every view model has a passing deallocation test; no `assign(to:on: self)` in the code base
- [ ] Total coverage shown in CI is ≥ 50% (team target 65%); data layer around 85% is a goal, not a gate

## Risks

| Risk | Fallback |
| --- | --- |
| Others blocked waiting on the repository | In-memory repo merged at kickoff; same protocol |
| Async Combine tests are flaky | Use `XCTestExpectation` with a 1 s timeout; never `sleep` |
| A save runs before the file is loaded and wipes old entries | The repository reads the file in `init`; every action is queued after the read ([ADR 004](adr/004_repository_api.md)) |
| Screens built against the in-memory repository break when switched to the file one | `InMemoryMoodRepository` copies the file repository's timing and order |
| Schema changes mid-project | The `schemaVersion` envelope; new fields are optional |
| Weather takes too long | Field is already optional; drop the service without touching anything else |
| Xcode 26 MainActor default breaks background encoding | Data layer marked `nonisolated` from the first commit ([ADR 006](adr/006_mainactor_default_and_nonisolated_data_layer.md)) |
| UI tests flaky on slow CI simulators (seen in HW4: one query took 4–25 s) | 20 s predicate waits in the shared base class; `-parallel-testing-enabled NO` |

## Reused from earlier coursework

All of these are in `~/SE250`. They are references to adapt, not code to copy.

| From | What we take | Where it goes |
| --- | --- | --- |
| HW4 `Catinder/FavoritesStore.swift` | Atomic JSON write to Application Support, injected file URL, `nonisolated` class | `FileMoodRepository` |
| HW4 `CatinderTests/FavoritesStoreTests.swift` | UUID temp folder per test with cleanup in `tearDown`; persists-across-instances and corrupt-file tests | `FileMoodRepositoryTests` |
| HW4 `Catinder/AppEnvironment.swift` + `SceneDelegate.swift` | Launch flags parsed in a testable struct; composition root builds dependencies before any UI; reset only when asked | `AppEnvironment`, Member 4's `SceneDelegate` |
| HW4 `CatinderUITests/UITestHelpers.swift`, `PersistenceUITests.swift` | UI test base class with predicate waits; terminate-and-relaunch tests | `MoodJournalUITestCase`, `PersistenceUITests` |
| HW4 `test.yml` | GitHub Actions workflow | `.github/workflows/tests.yml` |
| HW4 `DiscoveryViewModel.swift` | `Task` with `[weak self]` and cancelling the request in flight | Example for Member 4's weather fetch, if built |
| HW3 `StudentSeedData.swift` | Fixed UUIDs in seed data | `DemoDataSeeder` |
| HW3 `StudentStoreMutationTests.swift`, HW5 `Cart.swift` | All checks before any mutation; tests that assert "unchanged after a throw" | Repository failure tests |
| HW3 `UIViewController+Alert.swift` | Error-to-message mapping kept outside the store | `RepositoryError: LocalizedError`; alert helper in the View layer (Member 2) |
| HW5 `Package.swift` | Module boundaries enforced by the compiler | Considered and rejected for time ([ADR 005](adr/005_model_and_project_setup.md)) |
| HW2 `TaskProcessor` (actor + task group) | Actor-based concurrency | Considered and rejected ([ADR 003](adr/003_gcd_serial_queue_and_combine.md)) |

**HW4 lessons to share with the team at kickoff**

- XCUITest treats a disabled but visible button as hittable. Hide controls that must not be tapped (for example, Save before a mood is picked) if a test checks "not hittable".
- If a table cell is itself an accessibility element, its buttons are hidden from XCUITest. Keep `isAccessibilityElement = false` on cells that contain buttons.
- Accessibility IDs follow `screen.element`, for example `log.save`, `history.entry.<id>`, `nav.insights`, as in HW4's `nav.favorites` and `favorite.remove.<id>`.
- HW4 bound view models with `NotificationCenter` + closures. Here we use Combine, which is a good before-and-after for the slides.

## Deliverables for the presentation and report

- Slide: layer diagram (View → ViewModel → `MoodRepository` → file), highlighting the serial queue and main-queue delivery
- Slide: one concurrency example (serial queue + `receive(on:)`) and one memory example (`[weak self]` + `deinit` log, Memory Graph screenshot)
- Slide: repository test list + coverage screenshot
- Work report: compiled from PR links collected per member during the project
