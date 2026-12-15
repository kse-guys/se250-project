# Member 4 worklog

## 2026-12-14 — Planning Insights and integration

**Lena's direction.** Use her Swift homework plans and the team's documentation as examples. Document decisions and verification during implementation and keep the architecture simple.

**Work completed with the assistant.** Reviewed the five local `apd-hw-*` plans, Alla's milestones and acceptance checks, Olesia's implementation plans and handovers, and the current app wiring on `dev` at `b1f239c`. Wrote the [Member 4 plan](PLAN.md) using the milestone-and-example format from HW4 and HW5. The streak and tag-ranking defaults are proposals for the first implementation.

**Verification.** Compared the plan with team items 10, 16, 17, 19 and 20, the data-layer contract and the existing Mood & Weather navigation. This session produced documentation. App tests are scheduled with the implementation milestones.

**Next.** Implement the calculator with fixed-date tests, starting with daily weighting and the 7/30-day boundaries.

## 2026-12-14 — Milestone 1, Insights calculations

**Lena's direction.** Implement the first milestone on `lena/insights` and document the work.

**Implementation.** The [calculator](../../MoodJournal/ViewModels/Insights/InsightsCalculator.swift) groups entries by local day and gives each logged day equal weight. It also returns seven chart points, keeping gaps for missing days. The implementation uses the proposed 30-day tag ranking and yesterday's streak rule. Tags with equal scores are returned in model declaration order, including ties across all represented tags. The reference instant is inclusive and later entries are excluded.

**Verification.** All nine [calculator tests](../../MoodJournalTests/InsightsCalculatorTests.swift) passed on iPhone 17, iOS 26.5 (Xcode 26.6). They include the 23-hour day in Kyiv, a 35-day streak and the difference between weighting days and weighting tagged entries. The full unit target ran 349 tests: 348 passed, one expected failure in the existing leak-detection test, zero unexpected failures. The memory-rules script passed.

**Next.** Bind these results to the repository in `InsightsViewModel` for milestone 2.

## 2026-12-14 — Milestone 2, Insights tab

**Lena's direction.** Implement the next milestone on `lena/insights` and keep documenting the work.

**Implementation.** [InsightsViewModel](../../MoodJournal/ViewModels/Insights/InsightsViewModel.swift) combines the repository's entries and load outcome with the same significant-time-change notifications used by Today. It exposes one view state, with a distinct read error and an empty state. [InsightsViewController](../../MoodJournal/Views/Insights/InsightsViewController.swift) shows both averages, the streak, tag results and a seven-day chart. Each chart column exposes its full date and score or missing value to VoiceOver. The tab uses the shared repository and retains the existing Mood & Weather route through the injected factory.

**Verification.** On iPhone 17 with iOS 26.5, ran the full unit target and the Insights, Mood & Weather and app shell UI suites. XCTest reported 358 passes, one expected failure in the existing leak-detection test, and zero unexpected failures. The Insights UI test opens the tab before saving a Good mood and verifies that both averages refresh to 4 and the streak to one day. Inspected the seeded chart screenshot in Dark Mode at the largest Dynamic Type size. The memory-rules script passed.

## 2026-12-14 — Insights visuals

**Lena's direction.** Show the Log mood faces in the averages and add a visible scale to the chart.

**Implementation.** Reused `MoodBallView` for both periods, rounding only to choose a face. VoiceOver reads the mood name and the numerical average. Added labeled grid lines for values 1 through 5 and increased their vertical spacing at larger text sizes.

**Verification.** All five selected Insights controller and UI tests passed on iPhone 17 with iOS 26.5. Inspected the screenshots after logging a Good mood and with seeded data in Dark Mode at the largest Dynamic Type size.

**Scale follow-up.** At Lena's request, replaced the numbers beside the chart with five small Log faces, from Great at the top to Awful at the bottom. Each face aligns with its grid line. VoiceOver still gives the date and numeric score for each day. Both Insights UI tests passed, and the updated screenshots were checked in light and dark appearances.

## 2026-12-14 — Tag podium

**Lena's direction.** Use the reference for the Mood by tag card and reuse the app's UI components.

**Implementation.** Reused the existing Insights card, tag symbols, mood colors and UIKit stack views. The calculator now returns a ranking with each tag's 30-day mean. The card shows up to three tags, with positions 2–1–3 for a three-tag podium and the lowest average in a separate row. Ties share a place and follow model order, and a full tie shows a shared average. The podium becomes a vertical list at accessibility text sizes.

**Verification.** All 23 selected Insights and Mood & Weather tests passed on iPhone 17 with iOS 26.5. Checked tied ranks, podium order, the lowest-average row, the accessibility-size layout and the weather navigation. Inspected the simulator screenshot with seeded data.

## 2026-12-14 — Documentation review

Updated the README's tab wiring and demo instructions for the Insights change. The team table marks Insights as implemented locally, pending merge into `dev`. Final app wiring and the final README remain separate milestones. The [averaging ADR](adr/001_insights_averaging.md) records the day and tag weighting rules from the calculator.

**Memory checks.** [View model deallocation](../../MoodJournalTests/InsightsViewModelTests.swift#L84) and [controller deallocation](../../MoodJournalTests/InsightsViewControllerTests.swift#L61) passed on iPhone 17 with iOS 26.5. Alla owns the app-wide [Memory Graph check](../koalla05/LEAK_CHECK.md#step-4--memory-graph-member-1).

## 2026-12-14 — PR #4 review follow-up

Podium tiles and the lowest-average row use the color of their rounded mood score. The podium includes all tags tied at a qualifying place and uses rows if more than three qualify. The lowest-average row appears when its tags fall outside the podium. A journal with only older entries now has its own message, and controller tests cover this state, read failures and the podium edge cases.

**Verification.** All 27 selected Insights and Mood & Weather tests passed on iPhone 17 with iOS 26.5. The controller suite passed again after removing a Swift isolation warning in its test factory.

## 2026-12-14 — Milestone 3, app wiring

**Implementation.** Built per-scene `AppDependencies` on top of the process-wide `AppServices`. Log, Insights and the weather screen use the same repository. Moved the journal recovery alert from Today to the tab bar and made the claim process-wide. The History and Settings placeholders are still present on this branch. No History branch was published when checked.

**Verification.** Ran the full unit target and the app shell, Insights and Mood & Weather UI suites on iPhone 17 with iOS 26.5. XCTest reported 361 passes, one expected failure in the existing leak-detector test, and zero unexpected failures. The new UI test verifies that editing Good to Bad in Log updates the Insights average from 4 to 2. App shell tests cover recovery after selecting another tab and prevent repeat alerts across tab bar instances. The memory-rules script passed.

## 2026-12-14 — Milestone 3 scope and shared History integration

**Lena's decision.** Keep constructor injection in `SceneDelegate` using the existing `AppServices`. Count Insights wiring in milestone 2 and Settings wiring in milestone 4.

**Implementation.** Updated the branch to `dev` at `6eb9bc5`, which includes PR #5. Its History tab already uses the shared repository, day-change publisher and entry-form factory. Kept History's view model, views and tests as merged. Removed the local `AppDependencies` wrapper and preserved the process-wide recovery notice. Updated the plan, roadmap and Lena's work-distribution row.

**Test coverage.** The existing History suite covers logging, editing, deleting across a relaunch, search, filtering and accessibility. Extended the app-shell UI test to verify that the same record appears in History and Insights, an edit in History updates Log and both Insights averages, and deleting the last record clears all three tabs in the same session.

## 2026-12-14 — Milestone 4, Settings

Implemented the daily reminder and the two confirmed journal actions. The system pending request is the source of truth for reminders. Demo loading uses the existing seeder and one atomic repository replacement. Theme selection is outside this milestone.

Verified that a real repeating reminder delivered a foreground banner on iPhone 17 with iOS 26.5 after granting permission. The temporary delivery probe was removed from the final changes.

The targeted run passed 33 unit tests. The reminder UI scenarios and the cross-tab journal scenario passed in targeted runs after their fixes. The memory-rules script passed. The complete regression run was declined at the simulator permission prompt, so the final suite coverage and Settings deallocation tests are pending.
