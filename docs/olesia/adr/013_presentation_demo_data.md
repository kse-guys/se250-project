# ADR 013 — Presentation demo data and the in-app loader

- Status: **Accepted, amended 2026-12-13.** Olesia decided the richer data is **requested from the demo-data owner** (Member 1 per the git roadmap, or whoever the team agrees), not built by Member 2. Member 2 keeps the Settings button and `DemoDataLoader`. Request: [`../requests/2026-12-13-presentation-demo-data.md`](../requests/2026-12-13-presentation-demo-data.md).
- Related: Member 1's `DemoDataSeeder` (their ADR 005 §6), [Settings design §5.4 and §10](../specs/2026-12-13-settings-design.md)

## Context

The presentation runs in the Simulator, with a recorded backup video, and should also work on a real iPhone. Member 1's seeder gives 45 days of believable data, but it has two gaps:
- no weather, so Mood vs weather would be empty;
- only 1–2 entries today, so the jar would look sparse.

It can also only be loaded with the `-seedDemoData` launch flag, which needs Xcode.

## Decision

- **`PresentationDemoData.makeEntries(now:calendar:seed:)`** wraps the seeder **without changing it**:
  - the seeder's entries for today are replaced by 5 fixed ones (Good, Okay, Great, Bad, Good), spread between midnight and now;
  - every entry gets deterministic weather, biased by mood (good moods lean to clear, bad moods to rain or cloudy), with December temperatures from −6 to +4 °C;
  - the moods on earlier days stay unchanged.
- **`DemoDataLoader.replaceAll(with:)`** runs `deleteAll()`, then `add` one entry at a time, through the existing repository API. If it fails partway, the error shows and the user can retry.
- **Settings button:** "Load demo data", with the confirmation "Replace All Entries".
- **Launch flag:** `-seedDemoData` uses the presentation data through `AppServices`. `AppEnvironment`'s default stays Member 1's seeder, so their tests are unaffected.
- **Delete all data** removes entries only; the reminder and the theme stay.

## Alternatives considered

- **Edit Member 1's seeder:** it would break their deterministic tests and is their code.
- **Ask Member 1 for an atomic `replaceAll` repository API:** a better guarantee, but it changes the team contract for a demo-only feature.

## Consequences

- Better demo data and a button that works without Xcode.
- Loading is not atomic. Accepted.

## How we will check it

- `PresentationDemoDataTests`:
  - the output is deterministic;
  - every entry has weather;
  - exactly 5 entries are today, none in the future, at any hour;
  - ids are unique;
  - earlier moods are unchanged.
- `DemoDataLoaderTests`: the order of operations, the count, and stopping on failure.
- UI test: Load demo data, then Log shows 5 balls.
