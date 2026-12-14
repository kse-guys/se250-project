# Slide notes — Member 3: History

Draft for the final presentation (2–3 slides). Numbers are from the local run on 2026-12-14; update them from the final CI coverage report.

---

## Slide 1 — What I built: the History tab

**On the slide**

- Screenshot: History with seeded data ("This week", "Last week", "Nov 30 – Dec 6").
- Every entry, grouped by calendar week (the first weekday follows the user's region), newest first.
- Search across notes, moods and tags; tag filter menu; swipe to delete; tap to edit in the same form as Log.
- Empty, "no matching entries", loading and read-error states.
- Stretch: a **mood calendar** ("List | Calendar"). Each day shows its average mood ball; tap a day to see and edit its entries. Second screenshot: the calendar for the current month.
- Reuses Olesia's `MoodBallView`, mood colours and entry form; reads Alla's `MoodRepository`.

```
HistoryViewController ──(present)──► makeEntryForm(.edit(entry))   (Olesia's factory)
   │ render(state)            ▲ actions: search, toggleTag, delete
   ▼                          │
HistoryViewModel  ◄── entriesPublisher + loadOutcome + debounced search + tags + day changes
   │ delete(id)
   ▼
MoodRepository (Alla)
```

**Say:** "History has no reload button: the list follows the repository. An edit in the form, a save on Log or a delete here all arrive through the same Combine stream."

---

## Slide 2 — One technical decision: a diffable table keyed by entry id

**On the slide**

```swift
var snapshot = NSDiffableDataSourceSnapshot<Date, MoodEntry.ID>()   // week start → entry ids
...
let edited = entries.values.filter { entry in entriesByID[entry.id].map { $0 != entry } ?? false }
snapshot.reconfigureItems(edited.map(\.id))                         // same id, new content
let animate = hasAppliedSnapshot && view.window != nil && !UIAccessibility.isReduceMotionEnabled
dataSource.apply(snapshot, animatingDifferences: animate)           // no animation off screen or with Reduce Motion
```

- The first snapshot, a screen that is not visible and Reduce Motion all skip the animation.
- Items are **ids**, not whole entries: an edited entry keeps its row and is reconfigured in place instead of disappearing and reappearing.
- Search goes through Combine's `debounce` (300 ms); the debounce is injected, so tests check the rules without waiting.
- Memory: `[weak self]` in every `sink` and swipe handler; `assertDeallocated` proves the view model and controller are released.
- ADRs: `docs/vika/adr/001` (diffable table), `002` (search and tag filter).

**Say:** "If the item were the whole entry, changing the mood would be a delete plus an insert. Using the id is what makes the edit look like an edit."

---

## Slide 3 — Tests

**On the slide**

| Suite | Tests | What it checks |
| --- | --- | --- |
| `HistoryViewModelTests` | 18 | loading, read error, week grouping and titles, first weekday, day change, search rules, debounce, tag filter, delete success/failure/notFound, deallocation |
| `HistoryViewControllerTests` | 14 | states, "no matches" text and Clear Filters, sections and titles, VoiceOver label, edit in place, tap opens `.edit(entry)`, swipe delete, error alert, filter menu, deallocation |
| `HistoryUITests` | 6 | log → History → edit; swipe delete survives relaunch; search and "no matches"; tag filter with demo data; Dark Mode + largest text; accessibility audit |

- Coverage (local run, 2026-12-14): `HistoryViewModel` 97%, `HistoryViewController` 97%, `HistoryEntryCell` 100%; the whole app target 97.7%. Replace with the final CI numbers.
- The accessibility audit caught a clipped search placeholder at the largest text size; fixed by shortening it and moving the description into the VoiceOver hint.

**Say:** "Most History logic is in the view model, so 18 fast unit tests cover it without a simulator UI."
