# Member 3 worklog

## 2026-12-14 — History tab (#14) and its tests (#15)

**Vika's direction.** Study the project, list my tasks, then build the History tab. Vika commits and pushes herself.

**Research.** Read the roadmap, the work distribution, the repository contract (Alla's ADR 004), the entry form factory (Olesia's ADRs 003 and 009), Lena's Insights screen and tests as the closest example, the leak-check guide and the CI workflow.

**Decisions.** [ADR 001](adr/001_diffable_table_keyed_by_entry_id.md): a diffable table keyed by week start and entry id, so an edit reconfigures its row in place. [ADR 002](adr/002_search_and_tag_filter.md): search matches note, mood and tag names, every word must match, debounced by 300 ms; selected tags narrow the list (AND).

**Implementation.**
- [`HistoryViewModel`](../../MoodJournal/ViewModels/History/HistoryViewModel.swift), no UIKit: one `HistoryState` (loading, empty, no matches, read error, weeks; selected tags; delete error). Injected calendar, clock, day changes and debounce.
- [`HistoryViewController`](../../MoodJournal/Views/History/HistoryViewController.swift) and [`HistoryEntryCell`](../../MoodJournal/Views/History/HistoryEntryCell.swift): inset-grouped table, `UISearchController`, tag filter menu, swipe to delete, tap opens `makeEntryForm(.edit(entry))`; the form can open over an active search.
- `SceneDelegate`: the History placeholder is replaced; the tab keeps `nav.history`.

**Verification.** On iPhone 17 (iOS 26.5, Xcode 26.6), the full scheme with coverage: **389 unit tests and 18 UI tests, 0 failures**; app target coverage 97.7%; `HistoryViewModel` 97%, `HistoryViewController` 97%, `HistoryEntryCell` 100%. The memory-rules script passed. Checked by hand on the simulator with demo data: week sections, filter menu, edit in place, swipe delete.

**Found on the way.**
- The accessibility audit caught the search placeholder being clipped at the largest text size; it is now "Search", with the description in the VoiceOver hint.
- With the app's own dark override (`-appearanceMode dark`), `performAccessibilityAudit` reports "Contrast failed" for ordinary text on every screen (Insights too), so History is audited in the light appearance and checked in Dark Mode by screenshot. Worth knowing for the Dark Mode pass (#13).
- At accessibility text sizes the first tap on a tab or on the filter button is sometimes swallowed in UI tests; the History UI tests retry until the tab is selected or the menu is open.

**Next.** PR into `dev` and a review; the bug bash on a real iPhone ([checklist](BUG_BASH.md)); slides ([draft](SLIDES.md)).

## 2026-12-14 — Review of PR #5 (Olesia)

**Vika's direction.** Go through the review comments and fix the valid ones.

**Fixed.**
- Full swipe no longer deletes; the swipe action reports the repository's real result (`delete(_:completion:)`), so a failed delete slides the row back. ADR 001 updated.
- The tag menu stays open while picking tags and says "Show entries with all selected tags" (AND rule). ADR 002 updated.
- "No matching entries" names what is filtering (search, tags or both) and has a **Clear Filters** button; the status view moved from the table's background view to an overlay so the button receives taps.
- `errorMessage` → `deleteErrorMessage`, `dismissError()` → `dismissDeleteError()`.
- Rows show only the weekday and time (the week is in the header); VoiceOver keeps the full date.
- UI tests wait for a ready state (Today's jar on screen, the first row hittable) instead of retrying blindly. A bounded, commented retry stays only for system controls (tab bar, menu), whose first synthesized tap is sometimes dropped on iOS 26.
- PR link and the worklog file in the work distribution; the slide snippet now matches the code.

**Not changed.** Moving the snapshot diff (`entriesByID`, `weekTitles`) into the view model: it is about table rows, not screen state, and `HistoryViewControllerTests.testEditedEntryIsUpdatedInPlace` covers it. #14 stays ✅ in this PR, as the work distribution's own rule asks ("add the PR link in the same PR").

**Verification.** History unit tests 32/32 (18 view model, 14 controller). History UI tests 6/6, and the two flaky ones passed three runs in a row. Checked on the simulator: the menu keeps its checkmarks open, two tags narrow the list, Clear Filters resets search and tags.

## 2026-12-14 — Stretch: mood calendar in History

**Vika's direction.** Build the optional mood calendar in History.

**Implementation.** [ADR 003](adr/003_mood_calendar.md).
- [`MoodCalendar`](../../MoodJournal/ViewModels/History/MoodCalendar.swift): a pure function that builds a month (blank days before the 1st, each day's average mood and entry count, today, future days, the month summary).
- [`MoodCalendarViewModel`](../../MoodJournal/ViewModels/History/MoodCalendarViewModel.swift): month navigation (not past the current month), day selection (not in the future), today selected by default, read error, refresh on edits and day changes.
- [`MoodCalendarView`](../../MoodJournal/Views/History/MoodCalendarView.swift) and [`MoodCalendarViewController`](../../MoodJournal/Views/History/MoodCalendarViewController.swift): the month grid with mood balls, the selected day's entries below it (the list's `HistoryEntryCell`), tap to edit.
- `HistoryViewController`: a "List | Calendar" segmented control in the navigation bar; the calendar is a child controller, and search and the tag filter are hidden in calendar mode. `SceneDelegate` passes the calendar view model.

**Verification.** On iPhone 17 (iOS 26.5): the full unit target **408 tests, 0 failures** (12 new in `MoodCalendarTests`, 4 new in `HistoryViewControllerTests`); History UI tests 7/7 with the new calendar test, which passed every run. The memory-rules script passed. Checked by hand with demo data: the current month with today selected, the previous month, picking a day, the disabled "Next month" and future days.

**Found on the way.** The accessibility audit reported "Text clipped" (without naming an element) when the weekday names were allowed to shrink in their narrow columns. They now wrap instead of shrinking, and the audit passes. In one of two full runs of the History UI tests the older tag-filter test failed once; it passed three runs in a row on its own, and the calendar does not touch list mode.
