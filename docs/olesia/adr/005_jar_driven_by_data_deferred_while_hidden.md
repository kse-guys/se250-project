# ADR 005 — The jar is driven by repository data; animations wait until the jar is visible

- Status: **Accepted.** Builder's call after the design review on 2026-12-13, following from Olesia's intent in ADR 001. Confirmed by Olesia on 2026-12-13.
- Related: team [ADR 004 (repository API)](../../koalla05/adr/004_repository_api.md), [ADR 001](001_stay_on_log_after_save.md), [design §5.1 and §5.3](../specs/2026-12-13-log-screen-design.md)

## Context

- The ball should drop *because an entry was saved*, whoever saved it: the form, History edits and deletes, or later "delete all data".
- Member 1's repository publishes the new list **before** `add` succeeds (team ADR 004, rule 3). So the insert reaches `TodayViewModel` while the form sheet still covers the jar. If the jar animated at once, the drop would happen behind the sheet, and the demo moment would be lost.
- Edits and deletes made in History arrive while Today is on another tab.

## Decision

1. **Data drives the animation.** `TodayViewModel` compares each new list of today's entries with the previous one, using `JarDiff.make(old:new:)`, a pure function. The result is a `JarUpdate`: inserted, removed and changed balls. The form never talks to the jar.
2. **Deferred while hidden.**
   - `TodayViewController` calls `setJarVisible(false)` before presenting the form and in `viewWillDisappear`.
   - It calls `setJarVisible(true)` in the form's dismissal completion, in `presentationControllerDidDismiss` (for swipe-down) and in `viewDidAppear`. Page sheets do not call the presenter's appearance methods, so the completions are required.
   - While hidden, updates are merged: an insert followed by a remove cancels out, and an insert followed by a change stays an insert with the latest mood. On visible, the merged update is emitted once.
3. **`state` is never deferred.** Only the animation stream waits, so layout and VoiceOver always show current data.
4. **Bulk changes are re-placed, not animated.** The first load, a day change and "all balls removed" produce `isInitial = true`, and the jar cross-fades to the new set. A rain of 20 balls reads as a glitch.
5. **Cap.** The jar holds at most 24 balls, the newest of today. The diff runs on the capped list, so the 25th entry is a normal update: the oldest ball leaves and the new one drops.

## Alternatives considered

### Trigger the drop from the form's success callback

- **For:** simple.
- **Against:**
  - Couples the form to the jar.
  - History edits and deletes would not animate.
  - The timing is still wrong, because the sheet is still on screen.

### Animate immediately, without deferral

- **Against:** the drop happens behind the sheet or on a hidden tab, so nobody sees it.

## Consequences

**Good**

- Any source of change animates correctly.
- The diff is a pure function with simple unit tests.
- The form stays reusable ([ADR 003](003_two_view_models_and_entry_form_factory.md)).

**Bad / costs**

- The view model holds a small pending-update buffer and needs merge rules and tests.
- The view controller must call `setJarVisible` in every appearance path. Missing one means a delayed animation, not wrong data.

## How we will check it

- `JarDiffTests`: initial load, insert, remove, mood change, and a tag-only change producing no jar update.
- `TodayViewModelTests`:
  - updates are buffered while hidden, merged, and emitted once on visible;
  - a day change and remove-all produce `isInitial`;
  - the cap is applied.
- Integration test: saving through `LogMoodViewModel` with the real `FileMoodRepository` produces an insert in `TodayViewModel`.
