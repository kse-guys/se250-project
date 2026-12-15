# Request: presentation demo data (from Member 2 to the demo-data owner)

Date: 2026-12-13 · From: Olesia (Member 2) · Status: requested, not built by Member 2

## Why

Today `-seedDemoData` loads 45 days from `DemoDataSeeder`. For the live demo and the backup video we need two more things:

1. **A full jar today.** The Log tab shows today's entries as balls in a jar. The seeder gives 1–2 entries for today, so the jar looks empty on stage.
2. **Weather on every entry.** The Mood vs weather view needs `MoodEntry.weather`. Seeded entries have none, so that view would be empty.

## What we need

A function that returns the presentation data set:

```swift
nonisolated enum PresentationDemoData {
    static func makeEntries(now: Date = Date(),
                            calendar: Calendar = .current,
                            seed: UInt64 = DemoDataSeeder.defaultSeed) -> [MoodEntry]   // newest first
}
```

The same function could also be an option on `DemoDataSeeder`, as long as the signature above exists, because the Settings "Load demo data" button calls it.

### Rules

- **Earlier days:** the same 45 days as `DemoDataSeeder.makeEntries`, with the same moods, tags, notes and dates. Only `weather` is added.
- **Today:** exactly **5 entries**, replacing the seeder's entries for today.
  - Moods in time order: **Good, Okay, Great, Bad, Good**.
  - Tags follow the seeder's usual pattern.
  - Times are spread evenly between midnight and `now`: `start + k·(now − start)/6` for k = 1…5, with at least 1 second between entries. None may be in the future, even if the demo runs at 00:03.
  - Fixed ids `E0000000-0000-0000-0000-00000000000N`, where N = 1…5 and 1 is the oldest.
- **Weather on every entry**, deterministic from the seed:
  - The condition leans on the mood, so the Mood vs weather view shows a pattern. Great and Good are mostly `.clear`, Okay is mostly `.cloudy`, Bad and Awful are mostly `.rain` or `.cloudy`, with occasional `.snow` and `.fog`.
  - The temperature is December in Kyiv: −6 to +4 °C, rounded to 0.1.
- **Deterministic:** the same `now`, `calendar` and `seed` always give the same output.
- **`-seedDemoData`:** `AppServices.make` passes this function to `environment.prepareStore(in:makeDemoEntries:)`. `AppEnvironment`'s default stays `DemoDataSeeder`, so the existing `AppEnvironmentTests` don't change.

### Tests we'd expect

- the output is deterministic;
- every entry has weather in the stated range;
- exactly 5 entries today, with moods in the stated order;
- no entry is in the future, including at 00:03;
- ids are unique;
- earlier days keep the seeder's moods, tags and dates;
- among Great and Good entries, `.clear` is the most common condition.

## What Member 2 builds on top

- The Settings "Load demo data" button: confirmation, then `deleteAll()`, then `add` for each entry, through `DemoDataLoader`.
- The UI test "Load demo data → the Log jar shows 5 balls".
- The scripted backup demo video, which launches with `-seedDemoData`.

Until this exists, Member 2 uses `DemoDataSeeder.makeEntries` in the button, so nothing is blocked.
