# ADR 004 — Repository API: live publisher plus a result publisher per action

- Status: **Proposed.** Written by Member 1 on 2026-12-12 and revised after an independent review; the team ratifies it at kickoff. This is the contract Members 2–4 code against.

## Context

- All three view models need the current list of entries and must update when it changes.
- The Log screen must show an error if a save fails (the roadmap's view model tests check "error state on failed save").
- Tests must be able to replace the repository with a mock.
- Nothing may save before the existing file has been read. Otherwise the file would be rewritten from an empty list and earlier entries lost (found in the review, session 4).

## Decision

```swift
import Combine
import Foundation

/// All callers are view models, which are MainActor, so the protocol says so explicitly.
/// `FileMoodRepository` is `nonisolated` and still satisfies it (ADR 006).
@MainActor
protocol MoodRepository: AnyObject {
    /// All entries, newest first (ties broken by `id`). Replays the latest value to new subscribers.
    /// Emits nothing until the file has been read, so screens never show a false "no entries" state.
    /// Values are delivered on the main queue.
    var entriesPublisher: AnyPublisher<[MoodEntry], Never> { get }

    /// The result of the initial read, emitted once and replayed to new subscribers.
    /// Member 4's composition root subscribes and shows a one-time alert for `.recoveredFromCorruptFile`.
    var loadOutcomePublisher: AnyPublisher<LoadOutcome, Never> { get }

    func add(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError>
    func update(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError>
    func delete(id: MoodEntry.ID) -> AnyPublisher<Void, RepositoryError>
    func deleteAll() -> AnyPublisher<Void, RepositoryError>
}

nonisolated enum LoadOutcome: Equatable {
    case loaded(count: Int)
    case recoveredFromCorruptFile(backup: URL)
    case readFailed(String)   // file exists but could not be read; writes are refused
}

nonisolated enum RepositoryError: Error, Equatable {
    case notFound(MoodEntry.ID)
    case readFailed(String)
    case writeFailed(String)
}
```

### Implementation rules

1. **Load in `init`.** `FileMoodRepository.init(directory:)` queues the file read on its serial queue straight away. Every action is queued after it on the same queue, so nothing can save first. There is no public `load()` that someone could forget to call.
2. **Actions are eager.** `add`, `update`, `delete` and `deleteAll` start their work when called and return a `Future`, which stores its result for a subscriber that arrives later. If a caller forgets to subscribe, only the error message is lost, never the save.
3. **The list updates first, then success.** The repository writes the file on its queue. Then one main-queue block sends the new list and completes the action, in that order. When a view model sees "saved", the list has already changed. View models must not add a `receive(on:)` hop, which could reverse that order ([ADR 003](003_gcd_serial_queue_and_combine.md)).
4. **On failure, nothing changes.** If a write fails, the in-memory list stays as it was, nothing is sent, and the action fails.
5. **One way to read.** `entriesPublisher` is the only way to read data. There is no `fetch()` that could get out of sync with it.
6. **A repeated `add` changes nothing and succeeds** (decided by Alla after the code review, session 9). History keys its cells by `id`, so a duplicate would crash the diffable data source. A double-tapped Save is now harmless and never shows an error.
7. **A read failure is not an empty journal.** After `.readFailed`, `entriesPublisher` emits `[]` so screens can render. A screen's empty state must check `loadOutcomePublisher` and show an error instead of "No entries yet".

### Test doubles

| Type | Lives in | Used for | Delivery |
| --- | --- | --- | --- |
| `InMemoryMoodRepository` | App target | Screens before the file repository is ready (the roadmap's kickoff "mock" is this type) | Same as the file version: `DispatchQueue.main.async`, list first, then success |
| `MockMoodRepository` | Unit test target | View model tests: records calls, returns `Fail(error:)` or `Just(())` as configured. Set `echoesWrites = true` when the view model reacts to the list changing. Pass `emitsImmediately: false` to test the "still loading" state: nothing is published until `finishLoading()` | Synchronous, so tests stay short |

`InMemoryMoodRepository` deliberately copies the file repository's timing. If it updated instantly, screens built against it all morning could break at integration.

Typical view model usage:

```swift
repository.add(entry)
    .sink(receiveCompletion: { [weak self] completion in
        if case .failure(let error) = completion { self?.errorMessage = error.localizedDescription }
    }, receiveValue: { [weak self] in self?.didSave = true })
    .store(in: &cancellables)
```

## Alternatives considered

### `Deferred { Future }` (lazy actions)

This was our first version. It is standard Combine, but `_ = repository.delete(id:)` with no subscriber silently does nothing, which is an easy bug to make under time pressure. **Rejected in favour of eager actions.**

### A public `load()` the app must call first

This was also our first version. If the composition root forgot to call it, or a save ran before it finished, the file would be overwritten with only the new entry. We also considered failing actions with `.notLoaded`, or a lazy `ensureLoaded()` on every action. **Rejected in favour of loading in `init`**, which leaves nothing to forget and the fewest code paths.

### Publisher plus fire-and-forget actions (errors on a separate `errorPublisher`)

- **For:** simpler call sites.
- **Against:** an error no longer belongs to the action that caused it. If History deletes while Log saves, both screens see both errors.

### Completion handlers only (`fetch(completion:)`, `save(_:completion:)`)

- **For:** familiar, and no Combine at the boundary.
- **Against:** no live updates. Every screen would refetch on `viewWillAppear` and could show stale data. It also drops the Combine story that ADR 001 relies on.

### `async throws` methods

Rejected for the same bridging reasons as in [ADR 003](003_gcd_serial_queue_and_combine.md).

## Consequences

- View models need only `sink` and `store(in:)`, with one pattern for every action.
- Demo seeding and `-resetData` must change the file **before** the repository is created, because the repository reads the file in `init` ([ADR 005](005_model_and_project_setup.md) §6).
- Adding a method to the protocol means updating three conforming types. This is acceptable, and the compiler points to each one.
