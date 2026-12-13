# Suggested commits and PR text (Task 12, Ruling M)

Nothing was committed, pushed or opened by the agents. This file lists the commits for you to make yourself, oldest first, one per plan task, then the PR description and the messages to send first.

## Read this first

- **What actually happened:** commits 0–9 below were made one by one. Olesia then merged the remaining steps into three commits: Mood & Weather (10–13), app wiring with placeholders, the appearance menu and all integration/UI tests (14–16 without screenshots), and docs with screenshots (16–17). The list below is kept as the original plan.

- Branch: `olesia/log-screen` (from `dev` f556124). HEAD is still f556124; everything is in the working tree.
- Many files were edited by later tasks (review fixes, Task 11 polish, Ruling L). The working tree holds the **final** content of each file, so each file goes into the commit of the task that created it, in its final form. Later commits therefore never touch those files again.
- **Per-commit builds were NOT verified.** Only the final working tree was built and tested. The order is chosen so that dependencies come first (`SceneDelegate.swift` uses every screen, so it is committed late, in the Task W5 commit), but a middle commit may still fail to build. If you want to know, check out each commit and build it, or squash steps 1-16 into fewer commits.
- **Do not commit** `docs/olesia/specs/.impeccable/hook.cache.json` (a tool cache) or anything under `.superpowers/` (already git-ignored).
- Every message ends with the Co-Authored-By line below. Replace `<files>` with the list under each commit.
- Check before each commit: `git status --short` shows only the files you expect.

## Commit sequence

### 0. Design record (docs)

Files:

- `README.md`
- `docs/` (everything except the paths excluded in the command below: screenshots, COVERAGE.md, COMMITS.md, AGENT_WORKLOG.md, LEAK_CHECK.md and the `.impeccable` tool cache)

```sh
git add README.md docs ':!docs/olesia/screenshots' ':!docs/olesia/COVERAGE.md' ':!docs/olesia/COMMITS.md' ':!docs/olesia/AGENT_WORKLOG.md' ':!docs/koalla05/LEAK_CHECK.md' ':!docs/olesia/specs/.impeccable'
```

Message:

```
docs(log): design, ADRs 001-016, plan and work distribution

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 1. Task 1

Files:

- `MoodJournal/Views/Components/Theme.swift`
- `MoodJournal/Views/Components/MoodLevel+Color.swift`
- `MoodJournal/Views/Components/MoodBallView.swift`
- `MoodJournalTests/MoodBallViewTests.swift`

Message:

```
feat(log): theme, mood colors and glossy MoodBallView

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 2. Task 2

Files:

- `MoodJournal/ViewModels/Today/JarModels.swift`
- `MoodJournal/ViewModels/Today/JarDiff.swift`
- `MoodJournalTests/JarDiffTests.swift`

Message:

```
feat(log): JarDiff and JarUpdate merge rules

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 3. Task 3

Files:

- `MoodJournal/ViewModels/Today/TodayViewModel.swift`
- `MoodJournalTests/TodayViewModelTests.swift`

Message:

```
feat(log): TodayViewModel with today filter, cap and deferred jar updates

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 4. Task 4

Files:

- `MoodJournal/ViewModels/EntryForm/EntryFormMode.swift`
- `MoodJournal/ViewModels/EntryForm/LogMoodViewModel.swift`
- `MoodJournalTests/Fakes/FakeWeatherProvider.swift`
- `MoodJournalTests/LogMoodViewModelTests.swift`

Message:

```
feat(log): LogMoodViewModel for new and edited entries

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 5. Task 5

Files:

- `MoodJournal/Services/Feedback/HapticsPlaying.swift`
- `MoodJournal/Services/Feedback/MotionPreferences.swift`
- `MoodJournal/Services/Feedback/TiltProviding.swift`
- `MoodJournalTests/Fakes/FeedbackFakes.swift`
- `MoodJournalTests/FeedbackServicesTests.swift`

Message:

```
feat(log): haptics, reduce-motion and tilt services behind protocols

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 6. Task 6

Files:

- `MoodJournal/Views/Today/MoodContainerView.swift`
- `MoodJournal/Views/Today/JarGeometry.swift`
- `MoodJournal/Views/Today/JarView.swift`
- `MoodJournalTests/JarGeometryTests.swift`
- `MoodJournalTests/JarViewTests.swift`

Message:

```
feat(log): JarView with segment collision boundary and reduce-motion path

- JarGeometry: centred jar, open-top wall segments on the inner glass
  face, lane-based spawn points above the mouth, segment-aware resting slots
- JarView: UIKit Dynamics (gravity, one collision behavior, item behavior),
  rest detector that freezes a settled pile so the animator pauses,
  Reduce Motion path with resting slots and fades, shrink-and-fade removal,
  cross-dissolve mood change, CAShapeLayer glass, VoiceOver summary
- MoodContainerView gains setBalls(_:) for initial and bulk re-placement
- Physics tests: 12 balls settle inside the jar; 24 settle below the rim
  at JarView.minimumHeight (340 pt)
- Fixes from review: a pending freeze can no longer freeze a just-dropped
  ball; removing a ball from a settled pile lets the others fall

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 7. Task 7

Files:

- `MoodJournal/Views/Components/MoodPickerView.swift`
- `MoodJournal/Views/Components/TagChipsView.swift`
- `MoodJournal/Views/Today/LatestEntryCardView.swift`
- `MoodJournalTests/ComponentViewsTests.swift`

Message:

```
feat(log): mood picker, tag chips and latest-entry card

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 8. Task 8

Files:

- `MoodJournal/Views/EntryForm/EntryFormViewController.swift`
- `MoodJournal/Views/EntryForm/EntryFormFactory.swift`
- `MoodJournalTests/EntryFormViewControllerTests.swift`

Message:

```
feat(log): entry form screen, discard confirmation and EntryFormFactory

- Cancel and swipe-down are blocked while saving, so the form cannot get stuck
- Factory dealloc test also proves the form's view is released (haptics path)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 9. Task 9

Files:

- `MoodJournal/Views/Today/TodayViewController.swift`
- `MoodJournalTests/TodayViewControllerTests.swift`

Message:

```
feat(log): Today screen wiring jar, picker, latest card and form

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 10. Task W1

Files:

- `MoodJournal/ViewModels/MoodWeather/MoodWeatherCalculator.swift`
- `MoodJournal/ViewModels/MoodWeather/ColorBlend.swift`
- `MoodJournalTests/MoodWeatherCalculatorTests.swift`

Message:

```
feat(weather): mood by weather calculator and colour blend

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 11. Task W2

Files:

- `MoodJournal/ViewModels/MoodWeather/MoodWeatherViewModel.swift`
- `MoodJournalTests/MoodWeatherViewModelTests.swift`

Message:

```
feat(weather): MoodWeatherViewModel

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 12. Task W3

Files:

- `MoodJournal/Views/MoodWeather/WeatherStyle.swift`
- `MoodJournal/Views/MoodWeather/GlossySymbolView.swift`
- `MoodJournal/Views/MoodWeather/WeatherSkyView.swift`
- `MoodJournal/Views/MoodWeather/TemperatureChartView.swift`
- `MoodJournalTests/WeatherComponentsTests.swift`

Message:

```
feat(weather): glossy symbols, animated sky and temperature chart

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 13. Task W4

Files:

- `MoodJournal/Views/MoodWeather/MoodWeatherViewController.swift`
- `MoodJournal/Views/MoodWeather/WeatherPageCell.swift`
- `MoodJournal/Views/MoodWeather/WeatherSelectorView.swift`
- `MoodJournal/Views/MoodWeather/MoodWeatherFactory.swift`
- `MoodJournalTests/MoodWeatherViewControllerTests.swift`

Message:

```
feat(weather): Mood & Weather screen with paging skies

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 14. Task W5 (carries the final SceneDelegate wiring)

Files:

- `MoodJournal/Views/Placeholders/InsightsPlaceholderViewController.swift`
- `MoodJournal/App/SceneDelegate.swift`
- `MoodJournalTests/InsightsPlaceholderViewControllerTests.swift`
- `MoodJournalUITests/MoodWeatherUITests.swift`
- `MoodJournalUITests/AppShellUITests.swift`

Message:

```
feat(app): tab placeholders and Insights entry to Mood & Weather

SceneDelegate is committed here in its final form, which also wires the Log
tab (ADR 009). It needs every screen above, so it cannot come earlier.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 15. Task 10 (tests)

Files:

- `MoodJournalTests/LogFlowIntegrationTests.swift`
- `MoodJournalUITests/LogMoodUITests.swift`

Message:

```
test(log): integration and UI tests for the Log flow

The wiring itself is in the previous commit; this one adds the tests that
prove it.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 16. Task 11

Files:

- `MoodJournalUITests/AccessibilityAuditUITests.swift`
- `MoodJournal/Services/Appearance/AppearanceStore.swift`
- `MoodJournalTests/AppearanceStoreTests.swift`
- `MoodJournalTests/Fakes/InMemoryAppearanceStore.swift`
- `docs/olesia/screenshots/*.png`

Message:

```
feat(log): shimmer, accessibility polish, appearance menu; screenshots

- MoodBallView: diagonal highlight shimmer (locations, 2.4 s, re-added on
  didMoveToWindow); re-layout on interface style change
- JarView: only a resting pile shimmers; none under Reduce Motion;
  Today forwards Reduce Motion changes as an empty update
- LatestEntryCardView: .notEnabled trait when disabled; ball pinned 44x44
  (was stretched by the stack)
- AccessibilityAuditUITests: performAccessibilityAudit on Log, form and
  the Mood & Weather empty state (also at AX-XXXL); the screen with
  weather data is not audited yet
- AppearanceStore: System / Light / Dark choice kept in UserDefaults; Today's
  appearance menu and SceneDelegate apply it to the window
- docs/olesia/screenshots: light, dark, large text, form, Mood & Weather

The shimmer code itself is already inside the earlier commits that own those
files (MoodBallView, JarView, TodayViewController, LatestEntryCardView). The
appearance menu code is likewise inside the TodayViewController and
SceneDelegate commits.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

### 17. Task 12

Files:

- `docs/olesia/AGENT_WORKLOG.md`
- `docs/olesia/COVERAGE.md`
- `docs/olesia/COMMITS.md`
- `docs/koalla05/LEAK_CHECK.md`

Message:

```
docs(log): coverage report, leak check and worklog

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

## Team messages to send BEFORE merging

**To Lena and Vika (ADR 009 and ADR 014, `SceneDelegate` change)** (Lena owns the shell, Vika's History uses the factory):

> Hi! My Log PR changes `SceneDelegate.makeTabBarController`. The new signature is `makeTabBarController(services:makeEntryForm:makeMoodWeather:motion:motionManager:)`, and the bar has four tabs (Log, History, Insights, Settings). I replaced only the Log tab (real screen) and the Insights tab (a placeholder with a "Mood & Weather" card, ADR 014). History and Settings stay placeholders. Vika: History gets the edit form from `makeEntryForm`, which is an `EntryFormFactory`: `(EntryFormMode, @escaping () -> Void) -> UIViewController` (the closure runs when the form closes); open it with `present(makeEntryForm(.edit(entry), { /* refresh if needed */ }), animated: true)`. `SceneDelegate` passes it into `makeTabBarController`; there is a comment at the History placeholder. Lena: Insights keeps the card with identifier `insights.moodWeather` that pushes Mood & Weather, please keep it when you build the real Insights. Whoever merges second resolves the small `SceneDelegate` conflict. ADRs: docs/olesia/adr/009 and 014.

**To Alla (demo data request)**:

> Hi! For the demo and the backup video I need two things in the demo data: weather on every entry and about 5 entries today, so the jar looks full and Mood & Weather has data. Details are in `docs/olesia/requests/2026-12-13-presentation-demo-data.md` (ADR 013). The Mood & Weather screen currently shows its empty state with the existing seed data.

## PR description (into `dev`, merge with "Create a merge commit")

**Title:** Log tab: mood jar, entry form, Mood & Weather screen

**Summary**

- Log tab (Today): a glossy mood jar driven by UIKit Dynamics, the 5-mood picker, the latest-entry card, and an entry form sheet for new and edited entries (tags, note up to 500 characters, optional weather, discard confirmation).
- Shared components: `Theme`, mood colours, `MoodBallView` (also for History and Insights).
- Mood & Weather screen (stretch), opened from Insights: paging animated skies, mood-by-weather calculation, temperature chart.
- Tab placeholders so every tab is reachable; `SceneDelegate` wiring (ADR 009, 014).
- Presentation effects behind protocols: haptics, Reduce Motion, tilt (ADR 007). `performAccessibilityAudit` UI tests pass on Log, the entry form and the Mood & Weather EMPTY state (demo data has no weather, so the screen with data is not audited yet).
- Fix found in the simulator: balls logged one at a time stacked into a vertical tower (every lone drop reused the same spawn point with no sideways velocity); drops now get a random sideways offset and nudge, with a regression test for 5 lone drops.
- Fixes from the final whole-branch review, each with a test: an entry could be lost by swiping the form down during Save; Mood & Weather pages misaligned after rotation; tilt kept running under the form sheet; midnight rollover of the jar is now tested.
- Docs: design records, ADRs 001-016, plan, coverage, leak check, worklog.

**ADRs** (all in `docs/olesia/adr/`): 001 stay on Log after save; 002 glossy mood jar; 003 two view models and a form factory; 004 one state struct per view model; 005 jar driven by data, deferred while hidden; 006 UIKit Dynamics jar with a theme seam; 007 effects behind protocols; 008 weather permission when the form appears; 009 SceneDelegate wiring; 010-013 Settings (handed to Lena) and demo data; 014 Mood & Weather from Insights and tab placeholders; 015 paging collection view; 016 weather sky and glossy symbols.

**How to test**

1. `xcodebuild test -project MoodJournal.xcodeproj -scheme MoodJournal -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -parallel-testing-enabled NO` (314 unit + 9 UI tests).
2. `sh scripts/check-memory-rules.sh`.
3. Run the app with `-resetData -disableWeather`: tap a mood on Log, save, see the ball fall into the jar; tap the latest card to edit; Insights > Mood & Weather (empty state until entries have weather; use `-seedDemoData` for the 45-day set).
4. Try Reduce Motion, Dark Mode and the largest Dynamic Type size.

**Coverage** (full table in `docs/olesia/COVERAGE.md`)

| Scope | Coverage | Target |
| --- | --- | --- |
| View models | 98.7 % | >= 90 % |
| Views | 98.0 % | >= 60 % |
| Member 2 files (all) | 97.4 % | - |
| Whole app target | 97.3 % | >= 50 % (course rule) |

**Leak check:** `assertDeallocated` tests for every view model and presented or pushed screen; after a scripted flow `heap` shows no `EntryFormViewController`, `LogMoodViewModel` or Mood & Weather instance. `leaks` could not be confirmed as a full scan (it reports the simulator app as "not debuggable"), so it is supporting evidence only (`docs/koalla05/LEAK_CHECK.md`).

**Screenshots** (`docs/olesia/screenshots/`): `log-light.png`, `log-dark.png`, `log-large-text.png`, `log-large-text-scrolled.png`, `form-light.png`, `mood-weather-light.png`, `mood-weather-dark.png`.

Heads-up for reviewers: `SceneDelegate.swift` changes (ADR 009, 014).

🤖 Generated with [Claude Code](https://claude.com/claude-code)
