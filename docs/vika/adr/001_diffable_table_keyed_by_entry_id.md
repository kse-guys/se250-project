# ADR 001 — History is a diffable table keyed by entry id

- Status: **Accepted** by Vika on 2026-12-14.

## Context

History shows every entry, grouped by week, and changes whenever the repository publishes: after an edit in History, a save on Log, a delete here or (later) "delete all data" in Settings. The roadmap asks for a diffable data source. The list must animate changes without reloading everything, and an edited entry must update its own row instead of disappearing and reappearing.

## Options

### `UITableView` + `UITableViewDiffableDataSource` (chosen)

- **For:** a native list with section headers, swipe actions and VoiceOver actions for free; easy to drive from unit tests (`cellForRowAt`, the swipe-actions delegate method).
- **Against:** section titles need a small data source subclass.

### `UICollectionView` with a list layout

- **For:** the most modern API; cell registrations and content configurations.
- **Against:** more setup for the same result; our cell is custom anyway, because it reuses `MoodBallView`.

### Plain `reloadData()`

- **Against:** no animation, scroll position and swipe state are lost on every change.

## Decision

- Sections are identified by the **start of the week** (`Date`), items by **`MoodEntry.ID`**, as the comment on `MoodEntry` recommends.
- The controller keeps the entries of the last snapshot. When an entry with the same id has a different mood, note, tags or date, its item is **reconfigured** in the new snapshot, so the row updates in place.
- The first snapshot is applied without animation; later ones animate.
- The view model groups and filters; the controller only turns weeks into a snapshot (no business logic in the view).

## Deleting (review on PR #5)

- A full swipe does **not** delete: `performsFirstActionWithFullSwipe = false`, so a long swipe while scrolling cannot remove a journal entry; Delete needs its own tap. An undo banner was considered and left out as more state for little gain.
- The swipe action's completion gets the repository's real result through `HistoryViewModel.delete(_:completion:)`. The repository publishes the shorter list before it reports success (ADR 004), so the row is already gone when UIKit hears `true`; on a failure it hears `false`, the row slides back and the alert explains why.

## Consequences

- Edits made in the form update the row in place; deletes animate away.
- Week titles come from the view model, so "This week" and "Last week" are unit tested.
