# Mood Journal roadmap

Dec 11, 2026 · @Alla

## Product scope

A UIKit app where users log their mood once or more a day and see patterns over time. The MVP is three screens; everything else is stretch.

| Screen | What it does | Priority |
| --- | --- | --- |
| Log mood | Pick a mood (1–5, emoji + color), add tags (sleep, work, sport, friends, study), write an optional note, save | MVP |
| History | Entries grouped by week, tap to edit, swipe to delete, filter by tag | MVP |
| Insights | 7- and 30-day average, custom-drawn mood chart, best and worst tags, current logging streak | MVP |
| Settings | Daily reminder time (local notification), delete all data | Stretch |
| Mood vs weather | Fetch the day's weather from the free Open-Meteo API and show mood by weather type | Stretch, only if day 2 morning runs ahead |

Data stays on the device in a JSON file (faster to build than Core Data). No accounts, no backend.

## Timeline

&#91;embedded content: 2-day plan · 4 tracks, 3 gates\]

All three screens work end to end by the evening of day 1. Day 2 afternoon is only polish, tests and the presentation.

## Two-day plan

Four people build in parallel from hour two. A one-hour kickoff writes the shared code first, so nobody waits on anyone.

1. **Day 1, 09:00–10:00 — Kickoff (everyone)**
   - Create the repo, Xcode project and a tab bar with three empty screens (Member 4 types, everyone agrees)
   - Write `MoodEntry`, the `MoodRepository` protocol and a `MockMoodRepository` together, so every screen is built against the mock
   - Turn on code coverage; agree on one PR per feature, tests included
2. **Day 1, 10:00–18:00 — Build the three screens in parallel** (tracks in the timeline above)
3. **Day 1, 18:00–19:00 — Integrate (everyone)**
   - Swap the mock for the real repository, merge everything, run end to end
   - Done when a logged mood shows up in History and Insights
4. **Day 2, 09:00–12:00 — Finish and test**
   - Edit flow, search and tag filter, daily reminder; each person writes the UI tests for their own screen
   - Feature freeze at 12:00: after this, only fixes, polish and tests
5. **Day 2, 13:00–15:00 — Polish and verify**
   - Dark Mode, Dynamic Type, VoiceOver labels
   - Leak check with the Memory Graph debugger; coverage to 65%
6. **Day 2, 15:00–17:00 — Ship**
   - Each person makes 2–3 slides on their own part: what they built, one technical decision, its tests. Member 4 merges the deck and writes the README; Member 1 compiles the work report
   - One full rehearsal, record a backup demo video, submit

## Architecture

MVVM with protocols and constructor injection. One simple rule keeps it honest: only View files import UIKit.

&#91;embedded content: MVVM layers · views to storage\]

- **Model** — `MoodEntry` struct (id, date, mood level 1–5, tags, note, optional weather). Plain Swift, `Equatable`.
- **Services** — `MoodRepository`, `NotificationScheduler`, `WeatherService` as protocols, with JSON file, UserNotifications and URLSession implementations. Tests swap in mocks.
- **ViewModels** — `LogMoodViewModel`, `HistoryViewModel`, `InsightsViewModel`. They take services in `init`, expose state with `@Published` and take user actions as methods.
- **Views** — view controllers and custom views. They subscribe to the view model and render; no business logic.
- **Composition** — `MoodJournalApp` holds the process-wide `AppServices`. `SceneDelegate` builds the scene's factories and injects the shared repository and other dependencies into each screen.

**Memory management**

- `[weak self]` in every Combine `sink` and escaping closure; cancellables stored per view controller
- Delegates and coordinator back-references declared `weak`
- `deinit` logging in debug builds to prove screens are released; a Memory Graph screenshot for the slides

**Concurrency**

- File reads and writes on a private serial `DispatchQueue`, results delivered with `receive(on: DispatchQueue.main)`
- The repository publishes entries through Combine, so all three screens refresh when data changes
- History search debounced with Combine's `debounce`
- Weather fetch, if built, with `URLSession.dataTaskPublisher`

## Testing plan

Target 65% coverage to leave a buffer over the 50% requirement. Most coverage comes from view models and pure logic, which need no UI. Each person writes the unit and UI tests for their own slice.

| Area | Test type | What to check |
| --- | --- | --- |
| `InsightsCalculator` | Unit | Weekly and monthly averages, streak with gaps, best and worst tags, empty data |
| View models | Unit with mock repository | Save disabled until a mood is picked; error state on failed save; history grouped by week; delete updates list |
| `MoodRepository` (JSON file) | Unit with a temporary folder | Save, fetch sorted by date, update, delete |
| `WeatherService` | Unit with stubbed `URLProtocol` | JSON decoding, network error path |
| Main flows | XCUITest | Log a mood and see it in History; delete an entry; open Insights |

Turn on code coverage in the test scheme from the first hour and check the number in every PR. Use `XCTestExpectation` or `async` tests for Combine publishers.

## Team work split

Each person owns one vertical slice: a screen or layer, its view model, its tests and its slides. Merges stay small and the work report writes itself.

| Member | Owns | Tests they write |
| --- | --- | --- |
| Member 1 — data layer | `MoodEntry`, JSON file repository on a background queue, Combine publisher, demo data seed, weather if ahead; app-wide leak check; compiles the work report | Repository tests |
| Member 2 — Log screen | Log screen UI, `LogMoodViewModel`, edit flow, animations; day 2 Dark Mode and accessibility pass | Log view model tests, Log UI tests |
| Member 3 — History | History list with diffable data source, delete, search and tag filter; bug bash on a real device | History view model tests, History UI tests |
| Member 4 — Insights and settings | App shell and dependency setup, `InsightsCalculator`, Insights screen, chart view, daily reminder with Settings screen; README, merging the slide deck | Calculator and Insights view model tests, Insights UI test |

Review each other's PRs within 30 minutes so nobody is blocked. Each person merges their own PR after one review. Note PR links per person as you go.

## Grading checklist and risks

Each rubric area is worth 8 of the 40 points; tick these off before submitting.

- [ ] **UI** — three or more working screens; system fonts, SF Symbols, Dark Mode, Dynamic Type, VoiceOver labels
- [ ] **Memory / concurrency** — weak references in closures and delegates; Combine bindings; background file saves; leak check done
- [ ] **Architecture** — view models free of UIKit; services behind protocols; dependencies injected
- [ ] **Tests** — coverage at 50% or more (aim for 65%); unit and UI tests both present
- [ ] **Presentation** — live demo, architecture diagram, one memory/concurrency example, coverage screenshot, what each person built
- [ ] **Repo** — README with screenshots and run instructions; work distribution report

**Risks and fallbacks**

- Repository not ready on day 1 → every screen is built against the mock from the kickoff
- Merge conflicts in the Xcode project file → build UI in code (no storyboards), merge small PRs often
- Chart takes too long → ship simple bars made of plain `UIView`s first
- Coverage short at 15:00 on day 2 → add calculator and view model tests first; they take minutes each
- Live demo fails → backup video from the rehearsal, demo data preloaded
