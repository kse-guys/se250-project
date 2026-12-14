# Member 3 implementation plan

Vika · 2026-12-14

## Scope and approach

My main deliverable is the **History** tab (items #14 and #15 in the [team work distribution](../WORK_DISTRIBUTION.md)). A person who has logged moods opens History and sees every entry grouped by week, newest first. They can search the notes, filter by tags, swipe to delete an entry and tap an entry to edit it in Olesia's entry form. My cross-cutting job is the bug bash on a real iPhone; the stretch item is a mood calendar.

The screen follows the app's UIKit + Combine MVVM architecture. `HistoryViewModel` reads the shared `MoodRepository` ([ADR 004](../koalla05/adr/004_repository_api.md)), applies the search and tag filter, groups the result by calendar week and publishes one `HistoryState`. `HistoryViewController` renders that state with a diffable data source and owns navigation: it opens the edit form through the injected `EntryFormFactory` ([Olesia's ADR 009](../olesia/adr/009_scene_delegate_wiring.md)). Decisions are in [`adr/`](adr/).

## Milestones

### 1. History view model · #14

- [x] `HistoryViewModel(repository:calendar:now:dayChanges:searchDebounce:)`, no UIKit. Combines `entriesPublisher`, `loadOutcomePublisher`, the debounced search text, the selected tags and day changes into one `HistoryState`.
- [x] Content states: loading, empty journal, no matches for the current search or filter, read error, weeks.
- [x] Group by `calendar.dateInterval(of: .weekOfYear)`, so the first weekday follows the user's region. Titles: "This week", "Last week", otherwise the date range ("Nov 17 – 23"). Titles refresh when the day changes.
- [x] Search matches the note, the mood name and the tag names, case- and diacritic-insensitive, debounced by 300 ms ([ADR 002](adr/002_search_and_tag_filter.md)).
- [x] Tag filter: an entry must have **every** selected tag ([ADR 002](adr/002_search_and_tag_filter.md)).
- [x] Delete through `repository.delete(id:)`. A failure shows an error message; `notFound` (already deleted elsewhere) is ignored.

**Acceptance criteria.** With `MockMoodRepository`: loading until the store is read; a failed read shows the repository's message instead of the empty state; entries on both sides of a week boundary land in different sections; search waits for the debounce; filters narrow the list and an empty result is "no matches", not "empty journal"; a failed delete shows the error and keeps the entry; the view model is released (`assertDeallocated`).

### 2. History screen · #14

- [x] `HistoryViewController(viewModel:makeEntryForm:)` with an inset-grouped table and a `UITableViewDiffableDataSource` keyed by week start and `MoodEntry.ID` ([ADR 001](adr/001_diffable_table_keyed_by_entry_id.md)). An edited entry is reconfigured in place.
- [x] Cells reuse Olesia's `MoodBallView`, mood colours and tag symbols. System text styles, Dynamic Type, Dark Mode, one VoiceOver element per entry with its mood, date, tags and note.
- [x] `UISearchController` for search; a filter menu in the navigation bar for tags.
- [x] Swipe to delete (VoiceOver gets it as an action automatically); tap opens `makeEntryForm(.edit(entry), …)` as a sheet.
- [x] Wire the tab in `SceneDelegate` in place of the placeholder; keep `nav.history`.

**Accessibility identifiers.** `history.table`, `history.entry.<uuid>`, `history.loading`, `history.empty`, `history.noMatches`, `history.error`, `history.search`, `history.filter`.

### 3. Tests · #15

- [x] `HistoryViewModelTests` (unit, mock repository).
- [x] `HistoryViewControllerTests` (rendering, edit presentation, swipe delete, error alert, filter menu, deallocation).
- [x] `HistoryUITests`: log a mood and see it in History; edit it from History; swipe to delete; search and tag filter with seeded data; History in Dark Mode at the largest text size.

### 4. Bug bash on a real iPhone · #15

- [ ] Run the app on a real iPhone with `-seedDemoData` and without it. Go through every tab: Log (jar, tilt, form), History, Insights, Mood & Weather, Settings. Check Dark Mode, the largest text size and VoiceOver.
- [ ] Record each finding in `BUG_BASH.md` with steps, expected and actual result, and the owner. Open a GitHub issue for each real bug.

### 5. Stretch: mood calendar (optional)

- [x] A month grid with the day's average mood colour, as a second view mode in History ("List | Calendar"). Tapping a day lists its entries; tapping an entry opens the edit form. [ADR 003](adr/003_mood_calendar.md).

### 6. Presentation · #19

- [ ] 2–3 slides: what History does, one technical decision (diffable data source keyed by id + debounced search), its tests and the History numbers for Alla's tests slide.
