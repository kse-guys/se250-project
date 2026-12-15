# ADR 002 — Store entries in a JSON file via Codable

- Status: Accepted (Member 1, 2026-12-12)

## Context

Entries must survive app restarts. Nothing leaves the device: no accounts, no backend. A heavy user would have a few hundred entries a year, each under 1 KB. The store has to be:

- ready early, so the screens can integrate with it
- easy to test in isolation
- simple to explain in a presentation slide

## Decision

- One file: `Application Support/MoodJournal/entries.json`.
- Contents: an envelope `{ "schemaVersion": 1, "entries": [MoodEntry] }`, encoded with `JSONEncoder` using the **default** date strategy (`.deferredToDate`, a `Double`).
  - We do not use `.iso8601`: it drops fractions of a second, so an entry would not equal itself after saving and reloading, and every round-trip and `XCTAssertEqual` test would fail.
  - The file is less readable by a person, but nobody reads it.
- Every change rewrites the whole file with `Data.write(to:options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])`. The system writes to a temp file and renames it, so a crash mid-write never leaves half a file.
- **File protection.** Mood notes are private, so the file is encrypted until the first unlock after a reboot. This is Apple's default for app data (session 10, after the PR review).
  - We first used `.completeFileProtection` (session 9). It also locks the file every time the screen locks. A save made just before the user locks the phone, or a future background action (for example from the reminder notification), would fail with `.writeFailed`. A read at a background launch would fail too, and the repository would then refuse every write until the next launch.
  - The extra privacy (the file is also locked between unlocks) is not worth those failures for a journal that is only on the device.
- Before the first write, the folder is created with `createDirectory(withIntermediateDirectories: true)`; `Data.write` fails if the folder is missing.
- The repository's initialiser takes the folder URL. Tests pass a fresh temporary folder that does not exist yet, which also tests folder creation.

**On load** (run in the repository's `init`, see [ADR 004](004_repository_api.md)), there are five cases:

| Situation | What happens | `LoadOutcome` |
| --- | --- | --- |
| No file | Start empty | `.loaded(count: 0)` |
| File decodes | Use it | `.loaded(count:)` |
| File from a **newer app version** (`schemaVersion` above ours). It is read **before** the entries, because a newer app's entries may not decode in this version | Keep it untouched, start empty, **refuse all writes** | `.readFailed(_)` |
| File **decodes wrongly** (a `DecodingError`) | Rename it to `entries.corrupt-<timestamp>.json` (plus a short random suffix if that name is taken), start empty, tell the user once | `.recoveredFromCorruptFile(backup:)` |
| File **cannot be read** (any other error, e.g. permissions or file protection before first unlock) | Keep the file untouched, start empty, **refuse all writes** with `.readFailed` | `.readFailed(_)` |

Only a file that really is corrupt gets moved aside. A valid file that could not be read is never replaced by an empty one. The app never crashes and never overwrites user data silently.

**Schema evolution.** New fields are added as optionals (for example `weather`), so old files still decode. `schemaVersion` is only bumped for a breaking change, which we do not expect within the project.

## Alternatives considered

### Core Data

- **For:** real queries, faulting, migrations, and it is Apple's own stack.
- **Against:**
  - A model file, a persistent container and context threading (`perform`, merge policies) cost hours before the first screen can save anything.
  - Tests need an in-memory store setup.
  - The model file is another thing to conflict on in a four-person merge.
  - At a few hundred records we need none of its query power. Loading everything into memory and filtering in Swift is fast enough.

### UserDefaults

- **For:** about five lines of code.
- **Against:** it is meant for preferences, not a growing user dataset. It is loaded into memory at launch, and graders would read it as a shortcut. We will still use it for the reminder time in Settings, which is a preference.

### Overwrite or fail on a corrupt file

- **Overwrite silently:** loses data with no trace. Rejected.
- **Fail loudly and refuse to write:** safest for the data, but the app becomes unusable until someone deletes the file by hand. The backup keeps the data recoverable *and* keeps the app working.

## Consequences

- Every write is O(n) in the number of entries. That is fine at our scale; we will revisit if a user ever has tens of thousands of entries.
- The whole dataset lives in memory, which makes Insights calculations trivial.
- Tests are fast and fully isolated (one temporary folder per test).
- Moving to Core Data later would only mean a new type behind the same `MoodRepository` protocol ([ADR 004](004_repository_api.md)).
