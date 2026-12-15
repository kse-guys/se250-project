# ADR 008 — Ask for location when the new-entry form appears

- Status: **Accepted.** Builder's call after the design review on 2026-12-13. Confirmed by Olesia on 2026-12-13. This refines the proposal to Member 2 in Member 1's [ADR 007](../../koalla05/adr/007_weather_stretch_goal.md).
- Related: [design §5.3](../specs/2026-12-13-log-screen-design.md)

## Context

Member 1's ADR 007 asks the Log view model to call `weatherProvider.requestPermissionIfNeeded()` "when the Log screen appears". The goal is that the system location alert is answered before the first save, so the save's 5-second weather timeout is not spent while the user reads the alert.

In our design the Log tab is the Today jar. Its view model (`TodayViewModel`) has no reason to know about weather, and asking on the first app launch goes against HIG privacy guidance: "Request permission only when your app clearly needs access" and "Avoid requesting permission at launch".

## Decision

- `LogMoodViewModel.onAppear()` calls `requestPermissionIfNeeded()`, **only in `.new` mode**. The form's view controller calls `onAppear()` from `viewDidAppear`.
- The system alert is modal, so it is answered before Save can be tapped. This keeps the protection Member 1 wanted.
- Edit mode keeps the entry's original weather, never fetches weather, and never asks.

## Alternatives considered

### `TodayViewModel` asks when the Log tab appears (Member 1's proposal)

- **Against:**
  - The alert appears on app launch, before the user has done anything.
  - It adds a weather dependency to a view model that does not use weather.

### Ask inside `save()`

- **Against:** the alert would appear after tapping Save, and the 5-second timeout would run while the user reads it. That is exactly the problem ADR 007 avoids.

## Consequences

**Good**

- Permission is asked in context, when the user starts logging a mood.
- `TodayViewModel` stays free of weather.

**Bad / costs**

- The first new-entry form opens with an alert on top. This is expected iOS behaviour.

## How we will check it

`LogMoodViewModelTests` with a fake weather provider:
- `onAppear()` in `.new` mode requests permission once;
- in `.edit` mode it never requests and never fetches.
