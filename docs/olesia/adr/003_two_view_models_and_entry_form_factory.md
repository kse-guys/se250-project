# ADR 003 — Two view models and an entry-form factory

- Status: **Accepted.** Decided by Olesia (Member 2) on 2026-12-13.
- Related: team [ADR 001 (MVVM)](../../koalla05/adr/001_mvvm_over_mvp_and_mvc.md), [ADR 009](009_scene_delegate_wiring.md), [design §5.2–5.5](../specs/2026-12-13-log-screen-design.md)

## Context

The Log tab does two jobs:

1. Show today's entries as balls in a jar.
2. Create or edit one entry in a form.

History (Member 3) must open the same form to edit an entry. The rubric's architecture band asks for "modularity, reusability, and testability". Lectures 1_2 and 1_4 teach services behind protocols and constructor injection (`UserManager(database:)`).

## Decision

- **`TodayViewModel`** handles the jar, the today filter, the latest entry and jar updates.
- **`LogMoodViewModel`** handles the form: mood, tags, note, Save, and the new or edit mode.
- **`EntryFormFactory`**, `(EntryFormMode) -> UIViewController`, builds the form. It is created once in `SceneDelegate` and passed through `init` to `TodayViewController`, and later to History.
- The form does not know who opened it. Today and History open it the same way: `makeEntryForm(.new(mood))` or `makeEntryForm(.edit(entry))`.
- **Update after PR review:** the factory now takes the dismiss callback, `(EntryFormMode, @escaping () -> Void) -> UIViewController`, and wires it into the form's `onDismiss`, so callers never unwrap or cast what it builds: `makeEntryForm(.edit(entry), { … })`.
- All classes are `final` (lecture 1_3). View models import only `Foundation` and `Combine`.

## Alternatives considered

### One view model for jar and form

- **For:** fewest files.
- **Against:**
  - One class with two responsibilities, which is weaker separation of concerns.
  - History would need the jar's view model just to edit an entry.

### Two view models plus a Coordinator

- **For:** the most "textbook" navigation.
- **Against:**
  - It adds a class and weak navigation references for a single form.
  - The roadmap marks the coordinator as optional.
  - Moving from a factory to a coordinator later is cheap: the coordinator would call the same factory.

## Consequences

**Good**

- Each view model has one job and its own test file.
- History reuses the form with one line.
- The form is independent of where it is presented.

**Bad / costs**

- More files than a single view model, though each is small.
- `SceneDelegate` must pass the factory around ([ADR 009](009_scene_delegate_wiring.md)).

## How we will check it

- No `import UIKit` under `ViewModels/`.
- `TodayViewModelTests` and `LogMoodViewModelTests` use `MockMoodRepository` and fakes only.
- `assertDeallocated` for both view models and both view controllers.
