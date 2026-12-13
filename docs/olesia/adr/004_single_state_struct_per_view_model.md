# ADR 004 — One published `State` struct per view model

- Status: **Accepted.** Proposed by the agent and accepted by Olesia with ADR 003 on 2026-12-13.
- Related: [ADR 003](003_two_view_models_and_entry_form_factory.md), [design §5.3](../specs/2026-12-13-log-screen-design.md)

## Context

The team's ADR 001 says view models expose state with `@Published`. The form has about eight pieces of state: mood, tags, note, saving, error, can-save, has-changes and title. Each `@Published` property needs its own subscription in the view controller, and every subscription is another place to forget `[weak self]`. Tests then have to check each property separately.

## Decision

Each view model publishes **one** value:

```swift
@Published private(set) var state: EntryFormState   // struct, Equatable
```

- `TodayState` and `EntryFormState` are value types (lecture 1_2: data as `struct`).
- Derived values such as `canSave` are computed inside the view model, so the view never decides them.
- One-off events that are not state, such as "saved, close the form" and "jar update to animate", are separate publishers: `didFinish` and `jarUpdates`.

## Alternatives considered

### One `@Published` property per field

- **For:** the most common style in tutorials.
- **Against:**
  - Many subscriptions in the view controller.
  - Fields can be observed in a half-updated combination.
  - Tests become long lists of separate assertions.

### Inputs/outputs protocols (RxSwift style)

- **For:** strict separation.
- **Against:** heavy for two screens and not taught in the course.

## Consequences

**Good**

- One `sink { [weak self] in self?.render($0) }` per screen.
- A test compares the whole state with one `XCTAssertEqual`.
- The state is always consistent.

**Bad / costs**

- `render` updates every view on each change. The views are cheap and UIKit skips no-op changes, so this does not matter here.

## How we will check it

- Each view model test asserts on `state` values.
- The CI rule from Member 1 still bans `assign(to:on: self)`.
