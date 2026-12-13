# ADR 006 — Keep Xcode 26's default MainActor isolation; mark the data layer `nonisolated`

- Status: Accepted (Member 1, 2026-12-12)
- Related: [ADR 003](003_gcd_serial_queue_and_combine.md) (serial queue), [ADR 005](005_model_and_project_setup.md) (model)

## Context

The course uses Xcode 26. A new app target from its template has these settings (seen in HW3 and HW4):

```
SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor
SWIFT_APPROACHABLE_CONCURRENCY = YES
SWIFT_VERSION = 5.0
```

With this default, **every type without an annotation is `@MainActor`**, including plain structs and their `Codable` conformances. That clashes with ADR 003:

- `FileMoodRepository` reads and writes its state inside `queue.async { … }`, which is not the main actor.
- `JSONEncoder().encode(entries)` runs on that queue. A main-actor-isolated `Codable` conformance must not be used there.

We have already hit this in this course. In HW4 (Catinder), `FavoritesStore` and `BreedFilter` had to be marked `nonisolated`. The MainActor-isolated version of a plain class also crashed on deallocation in unit tests with Xcode 26.3 (`pointer being freed was not allocated`), which was seen on CI; Xcode 26.6 did not reproduce it. **It happened again in this project** (first CI run of PR #1, session 9): `NoWeatherProvider`, a MainActor class with no stored properties, crashed the test host when released. Fixed the same way, by marking it `nonisolated`; it has no state to protect.

HW4's store was still used only from the main thread. It shows that `nonisolated` works with this toolchain, but not that it works on a background queue; this ADR's tests have to prove that part.

## Decision

Keep the template default for the target, and opt the data layer out explicitly:

```swift
nonisolated struct MoodEntry: Identifiable, Codable, Hashable { … }
nonisolated enum MoodLevel: Int, CaseIterable, Codable { … }
nonisolated enum MoodTag: String, CaseIterable, Codable { … }
nonisolated struct WeatherSnapshot: Codable, Hashable { … }
nonisolated enum RepositoryError: Error, Equatable { … }
nonisolated enum LoadOutcome: Equatable { … }
nonisolated struct StoredEntries: Codable { … }      // file envelope, encoded on queue
nonisolated enum DemoDataSeeder { … }                // runs before the UI exists
nonisolated struct SeededGenerator: RandomNumberGenerator { … }
nonisolated struct AppEnvironment { … }

/// All mutable state is confined to `queue`; see ADR 003.
nonisolated final class FileMoodRepository: MoodRepository { … }
```

**Extensions count too.** Under default isolation, members added in a separate `extension` are `@MainActor` even if the type is `nonisolated`. So we write `nonisolated extension MoodLevel { var emoji … }` and `nonisolated extension RepositoryError: LocalizedError { … }`.

**The protocol is explicitly `@MainActor`** ([ADR 004](004_repository_api.md)). All its callers are view models. A `nonisolated` class's members can satisfy MainActor requirements, so `FileMoodRepository` and the MainActor `InMemoryMoodRepository` both conform without isolation workarounds.

Everything else stays MainActor: view controllers, view models, `InMemoryMoodRepository` and test mocks. Combine delivers on `DispatchQueue.main` (ADR 003), so the view models' `sink` closures already run on the main thread.

## Alternatives considered

### Turn default isolation off for the whole target

- **For:** no `nonisolated` annotations, and it behaves like older Xcode versions.
- **Against:**
  - View controllers and view models lose the compiler's guarantee that they run on the main thread. Each of the four members would have to remember `@MainActor` by hand.
  - It differs from the template the reviewers know.
  - It changes a team-wide build setting to solve a problem in one layer.

### Make the repository an `actor`

Rejected in ADR 003: it needs bridging glue to Combine, and the rubric names GCD and Combine.

## Consequences

- The data layer's isolation is explicit and visible in code review. "Why is this `nonisolated`?" has a one-line answer, which makes a good slide.
- `FileMoodRepository` is not checked by the compiler for data races. Its safety comes from confining its state to the serial queue, so:
  - its stored state is `private`;
  - every access goes through `queue`;
  - a test of 50 back-to-back `add` calls checks that no update is lost.
- **Test targets do not get the default isolation** (verified in HW4's `project.pbxproj`: only the app target sets it). Every test class that touches the repository or a view model is marked `@MainActor`, as in HW4.

## How we will check it

- Clean build with no isolation warnings in `Model/` and `Services/`.
- A unit test encodes and decodes `MoodEntry` from inside a background `DispatchQueue` block.
- A unit test creates a `FileMoodRepository`, waits for its load to finish, releases it and checks that it was deallocated. This catches the HW4 deallocation crash and leaks at the same time.
