# ADR 003 — GCD serial queue for file I/O, Combine for delivery

- Status: Accepted (Member 1, 2026-12-12)

## Context

- File reads and writes must not block the main thread.
- Two saves that arrive close together (for example, saving a mood while History deletes one) must not interleave and lose an update.
- The UI must receive changes on the main thread.
- The rubric's top band names "effective concurrency techniques (e.g., Combine or GCD)".

## Decision

Inside `FileMoodRepository`:

- A private serial queue, `DispatchQueue(label: "mood.repository.io", qos: .userInitiated)`, owns the file and the in-memory array. All reads and writes of either happen on it, and only on it.
- The first block on the queue is the file read, queued from `init`. Every action runs after it, so no save can overwrite entries that were never loaded ([ADR 004](004_repository_api.md), rule 1).
- Each action builds the new array on the queue and writes it to disk. Only **after the write succeeds** does one `DispatchQueue.main.async` block send the list to the entries subject and then complete the action's promise, in that order. If the write fails, the in-memory state is not changed and nothing is published.
- **The Combine subjects are touched only on the main queue** (revised in session 6). The first version sent from the background queue and used `receive(on: .main)`. Our own test then caught a `CurrentValueSubject` delivering the same list twice when a send on the queue raced with a subscription on main. Publishing from main removes the race, and the main queue's first-in, first-out order makes "list before success" hold by construction.
- The entries subject is a `CurrentValueSubject<[MoodEntry]?, Never>` that starts as `nil`. It is exposed with `compactMap`, so subscribers get nothing until the load finishes, then always the latest list.
- The repository and the model types are `nonisolated`, because Xcode 26 makes everything `@MainActor` by default. See [ADR 006](006_mainactor_default_and_nonisolated_data_layer.md).

## Alternatives considered

### Swift `actor` with async/await

- **For:** the compiler checks for data races, and it is the modern approach.
- **Against:**
  - Our view models and view controllers talk Combine (ADR 001). Each call would need a `Task { }` bridge or a `Future` wrapping an `await`, which is more glue code and more to explain.
  - UIKit view controllers with `@MainActor` and strict concurrency checking produce many warnings to fix on a two-day schedule.
  - The rubric's examples are GCD and Combine, and the peer reviewers know them from the course.

### Actor for storage, Combine on the outside

- **For:** the strongest design, combining compiler-checked isolation with Combine for the UI.
- **Against:** it has both models' moving parts in one class. The benefit over a serial queue at our size is small, and the code would be harder to walk through in a 2–3 slide talk.

### Everything on the main thread

Rejected. File I/O on main is an HIG and performance anti-pattern, and it would earn nothing in the concurrency rubric row.

## Consequences

- A serial queue is easy to reason about: one operation at a time, in order. A test that calls `add` 50 times in a row, without waiting between calls, proves no update is lost.
- Writing before publishing means the UI never shows data that was not saved.
- The repository lives as long as the app, and a queue block that captures `self` strongly is released when it finishes, so there is no reference cycle here. `[weak self]` matters in the **view models' and view controllers'** `sink` closures, which is a review checklist item.
- View models must not add `receive(on:)` to the repository's publishers. Values already arrive on main, and an extra hop could deliver "saved" before the new list ([ADR 004](004_repository_api.md), rule 3).
- Async tests need `XCTestExpectation` because values arrive on a later main-queue turn.
