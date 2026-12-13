# se250-project

**Mood Journal** — the SE250 Apple Platform Development final project. A UIKit app (MVVM + Combine) for logging your mood and seeing patterns over time. The plan is in [`docs/Mood Journal roadmap.md`](docs/Mood%20Journal%20roadmap.md).

## Who does what

Read this before you start your part. Each member has one main slice (a screen or layer with its unit and UI tests), one job for the whole app, one stretch item, and 2–3 slides about their own part. Everyone reviews at least one other member's PR and merges their own PR into `dev` after one review, using **Create a merge commit**.

| | **Alla** (Member 1) | **Olesia** (Member 2) | **Vika** (Member 3) | **Lena** (Member 4) |
| --- | --- | --- | --- | --- |
| **Main slice** | ✅ Data layer: model, JSON repository on a background queue, Combine, launch flags, weather fetch | **Log** tab: mood jar with physics, entry form (new and edit), animations, shared mood balls and colours | **History** tab: entries by week, swipe to delete, search, tag filter, edit through Olesia's `makeEntryForm` | **Insights** tab: `InsightsCalculator` (7/30-day averages, best and worst tags, streak), custom chart; keep the "Mood & Weather" card |
| **Tests for the slice** | ✅ Repository tests (96% coverage) | Log view model, view, integration and UI tests | History view model tests and History UI tests | Calculator and Insights view model tests, Insights UI test |
| **Job for the whole app** | App-wide leak check and persistence UI tests (an entry survives a relaunch) | Dark Mode, Dynamic Type and VoiceOver pass; tab placeholders | Bug bash on a real iPhone | App shell: replace the placeholders with real screens, `AppDependencies` |
| **Stretch** | Presentation demo data (weather on every entry, 5 entries today); winter jar theme | **Mood & Weather** screen; Settings design (handed to Lena) | Optional: mood calendar in History | **Settings** tab and daily reminder (design ready) |
| **Presentation** | 2–3 slides | 2–3 slides and the backup demo video | 2–3 slides | 2–3 slides; merges the deck |
| **Docs** | Work distribution report | ADRs, worklog | — | README |

If Lena has too much open work, Settings or the README can move to Alla, whose data layer is done. Agree it in the chat and update this table.

## Where to start

- **Status of each item:** [`docs/WORK_DISTRIBUTION.md`](docs/WORK_DISTRIBUTION.md). Update your row in the same PR that finishes it.
- **Requests between members:**
  - [Settings handover to Lena](docs/olesia/requests/2026-12-13-settings-handover.md)
  - [Mood & Weather card on Insights](docs/olesia/requests/2026-12-13-insights-weather-entry.md)
  - [Presentation demo data](docs/olesia/requests/2026-12-13-presentation-demo-data.md)
- **Data contract:** `MoodRepository` ([ADR 004](docs/koalla05/adr/004_repository_api.md)). Read through `entriesPublisher`; write with `add`, `update`, `delete`, `deleteAll`. Use `MockMoodRepository` in view model tests.
- **Placeholders:** History, Insights and Settings start as placeholder screens, so every tab already opens. Replace yours with the real screen and keep the contracts in the requests above: History gets `makeEntryForm` (`(EntryFormMode, @escaping () -> Void) -> UIViewController`, passed into `SceneDelegate.makeTabBarController`), Insights keeps the Mood & Weather card.
- **Decisions** are recorded as ADRs in your own folder: `docs/<name>/adr/`.

## Run

Open `MoodJournal.xcodeproj`, choose the **MoodJournal** scheme and an iPhone simulator, then press ⌘R to run or ⌘U to run the tests. The launch arguments `-seedDemoData`, `-resetData` and `-disableWeather` are in the scheme, switched off.
