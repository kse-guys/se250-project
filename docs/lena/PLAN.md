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

**Acceptance criteria**

- With `MockMoodRepository`, a successful empty load shows the empty state. A failed read followed by an empty array shows the read error. Adding, editing and deleting entries updates the published metrics. Verify that the view model is released using the existing leak-test helper.
- In XCUITest, launch an empty journal, save one **Good** mood in Log and open `nav.insights`. Both averages show the Good face with a VoiceOver value of 4 out of 5. The streak is one day. Open Mood & Weather and return to Insights. Inspect the chart in Dark Mode at a large Dynamic Type size. The five faces on the scale align with their respective grid lines.
- With seeded data, display the top three places with the leader in the middle when three tags qualify. Tiles use the mood color for their score. Show the lowest average separately when its tags fall outside the podium. Tied tags share a place and all tags tied at a qualifying place appear. Use rows when more than three tags qualify or at accessibility text sizes.
- A journal with entries older than 30 days and none in the window shows a distinct message. A failed read shows the repository's error message.

### 3. Finish app wiring · #17

- [ ] Build a small `AppDependencies` in the app layer from the existing `AppServices`. Pass each screen just the dependencies it uses. Keep a single repository across windows, the current scene-owned motion manager and the existing entry-form and weather factories. [Current wiring](../../MoodJournal/App/SceneDelegate.swift)
- [x] Connect Insights to the shared repository and the app's day-change notifications. Preserve the existing tab identifier and Mood & Weather route.
- [ ] Connect History's edit action to `makeEntryForm` when Vika's screen lands. Connect Settings when milestone 4 lands. Preserve the existing tab identifiers and appearance switching.
- [ ] Show the agreed one-time notice when the repository recovers a corrupt file. Handle this at app composition so switching tabs cannot repeat the notice. [Data-layer integration checks](../koalla05/PLAN.md)

**Acceptance criteria.** Save in Log, open History, edit the mood and return to Insights. Both screens reflect the edit. Deleting the last entry clears Insights. Run the existing shell and Mood & Weather UI tests alongside this flow. The History integration check becomes runnable once Vika's screen is available.

### 4. Implement Settings · stretch, #10

The fourth tab already exists. Start with the reminder, then add the data actions and theme picker described in [Olesia's handover](../olesia/requests/2026-12-13-settings-handover.md). Her [Settings plan, S2–S8](../olesia/PLAN-settings.md) contains the proposed interfaces, identifiers and test cases.

- [ ] Replace the Settings placeholder. Give `SettingsViewModel` an injectable reminder scheduler. Ask for permission when the user enables reminders, schedule a single repeating notification at the selected local time, and refresh the switch when returning from system Settings.
- [ ] Confirm destructive actions before deleting entries or replacing them with demo data. Use the shared repository, prevent overlapping operations and surface failures. Use the existing seed until Alla's presentation dataset is available.
- [ ] Connect the jar theme picker when a second theme is available. The winter artwork and richer seed data are Alla's deliverables.

**Acceptance criteria.** With a fake scheduler, changing the time replaces the pending reminder, turning it off removes it, and denied permission leaves it off. Cancelling deletion preserves the journal. Confirming deletion clears Log and Insights. Test interrupted demo loading and report the actual result. Verify notification delivery on a device or simulator with permission granted.

### 5. Prepare the submission · #19–20

- [ ] Finish the existing README with screenshots of the integrated screens, verified run and test instructions, and the launch arguments used for the demo.
- [ ] Prepare my 2–3 slides around the working screen, one decision (daily weighting is a good example) and its tests. Assemble the team's slides and use the final integrated coverage figure. Send Alla the PR links and test evidence for her contribution report.
- [ ] Run the full scheme with coverage. The course threshold is 50% and the team target is 65%. Give Alla the Insights and Settings results for the [team leak check](../koalla05/LEAK_CHECK.md).

## Verification and work records

For each milestone, run its XCTest or XCUITest class first. Before integration, run the **MoodJournal** scheme with ⌘U on an available iPhone simulator and run `sh scripts/check-memory-rules.sh`. Record the simulator, test result and any remaining manual checks. Review coverage in the Xcode test report or the [CI summary](../../.github/workflows/tests.yml).

Update the checkboxes and [session worklog](AGENT_WORKLOG.md) as work lands. In each entry, distinguish Lena's decisions from implementation assistance and link the relevant diff, test result or screenshot. Add a short ADR under `docs/lena/adr/` when a decision changes an existing contract or has a trade-off worth explaining. Update the corresponding work-distribution row and PR link when a feature merges into `dev`.
