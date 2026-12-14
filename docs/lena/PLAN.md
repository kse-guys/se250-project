# Member 4 implementation plan

Lena · 2026-12-14

## Scope and approach

My main deliverable is a working Insights tab. A person who logs a mood should be able to open Insights and see how their recent mood, tags and logging streak have changed. I also own app wiring, the Settings stretch item, the final README and assembling the team slides. The item numbers below match the [team work distribution](../WORK_DISTRIBUTION.md).

I will keep the existing UIKit + Combine architecture. The data flows from the shared `MoodRepository` into `InsightsViewModel`, which calls a pure Swift calculator and publishes one screen state. The controller renders that state and handles navigation. The chart takes calculated daily values. This fits the existing app target and gives the calculations and the screen separate test entry points. [Repository contract](../koalla05/adr/004_repository_api.md) · [Existing view model example](../../MoodJournal/ViewModels/MoodWeather/MoodWeatherViewModel.swift)

## Milestones

### 1. Calculate mood insights · #16

- [x] Implement `InsightsCalculator` alongside the Insights view model. Pass entries, a reference date and a calendar into the calculation. Return the two averages, daily chart values, tag results and current streak.
- [x] Group entries by local calendar day. Include today and the preceding 6 or 29 days. Average the moods within each day, then average the days that contain entries. Keep missing chart days as gaps. [Team decision on dates and averages](../koalla05/adr/005_model_and_project_setup.md)
- [x] Cover the rules in `InsightsCalculatorTests` with fixed dates. Rank tags by mean mood per tagged entry over the last 30 days, return ties in `MoodTag.allCases` order, and keep yesterday’s streak active until today ends. Count consecutive days across the full journal, including streaks longer than 30 days.

The [Insights averaging decision](adr/001_insights_averaging.md) explains how the period and tag averages use the same journal entries.

**Acceptance criteria**

- Yesterday's moods of 1 and 5 and today's mood of 5 give a 7-day average of **4.0**. An empty period has no average. A date six calendar days ago counts in the week, a date seven days ago counts only in the month, and a date thirty days ago counts in neither period.
- With entries yesterday and the day before, the streak is 2. Adding two entries today changes it to 3. A missed day breaks the sequence. Test a window spanning a daylight-saving change with an explicit calendar time zone.
- An entry with two tags contributes to both. An untagged entry still contributes to daily mood. Cover no tags and equal scores, including the case where all represented tags tie.

### 2. Deliver the Insights tab · #16

- [x] Build `InsightsViewModel` around `entriesPublisher` and `loadOutcomePublisher`. Publish loading, empty, populated and read-error states. Recalculate on repository changes and when the calendar day changes, using the significant-time-change pattern already used by Today.
- [x] Replace `InsightsPlaceholderViewController` with a UIKit controller showing both averages, streak, a top-three tag podium with the lowest average below it, and a custom seven-day bar chart. Use the existing theme, tag symbols and system text styles. Give each chart day a VoiceOver description for its value or gap.
- [x] Keep the **Mood & Weather** card, its identifier `insights.moodWeather` and the injected `MoodWeatherFactory`. The weather screen already handles an empty dataset. Adapt the placeholder tests to exercise the real controller. [Integration request](../olesia/requests/2026-12-13-insights-weather-entry.md)
- [x] Connect `nav.insights` to the shared repository, the scene's day-change publisher and `MoodWeatherFactory`.

**Acceptance criteria**

- With `MockMoodRepository`, a successful empty load shows the empty state. A failed read followed by an empty array shows the read error. Adding, editing and deleting entries updates the published metrics. Verify that the view model is released using the existing leak-test helper.
- In XCUITest, launch an empty journal, save one **Good** mood in Log and open `nav.insights`. Both averages show the Good face with a VoiceOver value of 4 out of 5. The streak is one day. Open Mood & Weather and return to Insights. Inspect the chart in Dark Mode at a large Dynamic Type size. The five faces on the scale align with their respective grid lines.
- With seeded data, display the top three places with the leader in the middle when three tags qualify. Tiles use the mood color for their score. Show the lowest average separately when its tags fall outside the podium. Tied tags share a place and all tags tied at a qualifying place appear. Use rows when more than three tags qualify or at accessibility text sizes.
- A journal with entries older than 30 days and none in the window shows a distinct message. A failed read shows the repository's error message.

### 3. Verify History integration and finish app-shell behavior · #17

- [x] Compose the tabs in `SceneDelegate` from the existing `AppServices`. Pass dependencies through each screen's initializer. Keep one repository per process, the scene-owned motion manager and appearance store, and the existing factories. [Current wiring](../../MoodJournal/App/SceneDelegate.swift)
- [x] Verify the History wiring from PR #5. The `nav.history` tab uses the shared repository and opens the existing form in `.edit(entry)` mode through the injected `EntryFormFactory`.
- [x] Present the recovery notice from the app shell on `.recoveredFromCorruptFile`. The app delegate tracks whether the notice has been shown during the process. [Data-layer integration checks](../koalla05/PLAN.md)
- [x] Keep the app-shell regression tests and cover changes across Log, History and Insights in one UI test.

**Acceptance criteria**

- From an empty journal, save a **Good** mood in Log. History shows one entry, and both Insights averages are **4**.
- Edit that entry to **Bad** using the History form. History shows the same entry with its original ID, Log shows Bad as the latest mood, and both Insights averages are **2**.
- Delete the entry in History. History and Insights show their empty states, and Log clears the jar and latest entry. The updates are visible in the same app session.
- A recovered journal shows the notice with any tab selected. Dismissing the notice and switching tabs or recreating the tab bar does not show it again. A successful normal load and an unreadable file leave the notice hidden.
- The existing app-shell, History, Insights and Mood & Weather regression tests pass alongside the cross-tab flow.

### 4. Implement Settings · stretch, #10

The fourth tab covers the daily reminder and the two journal actions. The [Settings handover](../olesia/requests/2026-12-13-settings-handover.md) provides the screen design and notification behavior.

- [x] Replace the Settings placeholder and connect the screen to `nav.settings` in `SceneDelegate`. Inject the shared repository and the reminder scheduler into `SettingsViewModel`. Ask for permission when the user enables reminders, schedule a single repeating notification at the selected local time, and refresh the switch when returning from system Settings.
- [x] Confirm destructive actions before deleting entries or replacing them with demo data. Use the shared repository, prevent overlapping operations and surface failures. Replace the journal in one write and use the existing seed until Alla's presentation dataset is available. [Journal replacement decision](adr/002_atomic_demo_replacement.md)

**Acceptance criteria**

- Selecting `nav.settings` opens the reminder and journal sections. Enabling the reminder requests permission when needed and schedules one daily notification. Changing the time replaces the request, disabling the reminder cancels it, and denied permission keeps it off. Verify delivery on a device or simulator with permission granted.
- Confirming **Load demo data** replaces the journal in one write. Cancelling **Delete all data** preserves the journal. Confirming deletion clears Log, History and Insights.
- A failed replacement preserves the previous entries on disk and in memory. While a journal action is running, a second action is ignored.

### 5. Prepare the submission · #19–20

- [ ] Finish the existing README with screenshots of the integrated screens, verified run and test instructions, and the launch arguments used for the demo.
- [ ] Prepare my 2–3 slides around the working screen, one decision (daily weighting is a good example) and its tests. Assemble the team's slides and use the final integrated coverage figure. Send Alla the PR links and test evidence for her contribution report.
- [ ] Run the full scheme with coverage. The course threshold is 50% and the team target is 65%. Give Alla the Insights and Settings results for the [team leak check](../koalla05/LEAK_CHECK.md).

## Verification and work records

For each milestone, run its XCTest or XCUITest class first. Before integration, run the **MoodJournal** scheme with ⌘U on an available iPhone simulator and run `sh scripts/check-memory-rules.sh`. Record the simulator, test result and any remaining manual checks. Review coverage in the Xcode test report or the [CI summary](../../.github/workflows/tests.yml).

Update the checkboxes and [session worklog](AGENT_WORKLOG.md) as work lands. In each entry, distinguish Lena's decisions from implementation assistance and link the relevant diff, test result or screenshot. Add a short ADR under `docs/lena/adr/` when a decision changes an existing contract or has a trade-off worth explaining. Update the corresponding work-distribution row and PR link when a feature merges into `dev`.
