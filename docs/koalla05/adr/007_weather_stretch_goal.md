# ADR 007 — Weather stretch goal: device location, Open-Meteo, the Log view model asks

- Status: Accepted (Member 1, 2026-12-12). The Log view model's side is a proposal to Member 2.
- Related: [ADR 004](004_repository_api.md) (repository stays a pure store), [ADR 006](006_mainactor_default_and_nonisolated_data_layer.md) (isolation)

## Context

The roadmap lists "mood vs weather" as a stretch goal: fetch the day's weather from the free Open-Meteo API and show mood by weather type. `MoodEntry.weather` has been an optional field since ADR 005. The data layer is ahead of schedule, so we build the service now.

Open-Meteo needs coordinates and no API key. A live call on 2026-12-12 confirmed the response shape (`current.temperature_2m`, `current.weather_code` as a WMO code) and that errors come back as HTTP 400 with a `reason`.

## Decisions (made by Alla)

1. **Where:** the device location, through CoreLocation "when in use", one reduced-accuracy reading. If permission is denied or the location fails, the entry is saved **without** weather.
2. **Who attaches it:** the Log view model (Member 2) calls `CurrentWeatherProviding.currentWeather()` when saving and puts the result in `MoodEntry.weather`. The repository stays a pure store: no networking in storage, and saving never waits on the network inside the repository.
3. **When to ask for permission** (added after the code review, session 9): the Log view model calls `requestPermissionIfNeeded()` when the Log screen appears. The alert is then answered before the first save, so the time spent reading it does not use up the save's 5 s weather timeout. The rejected alternative was pausing the timeout during the alert, which would make the first save wait as long as the user takes to answer.

## Design

```swift
/// What the Log view model sees. Never fails: nil means "save without weather".
@MainActor protocol CurrentWeatherProviding: AnyObject {
    func requestPermissionIfNeeded()                              // call when the Log screen appears
    func currentWeather() -> AnyPublisher<WeatherSnapshot?, Never> // call when saving
}
```

| Type | Job | Isolation |
| --- | --- | --- |
| `LocationProviding` / `CoreLocationProvider` | One reading from `CLLocationManager`, asking permission first if needed | MainActor (CoreLocation calls its delegate on the thread that created the manager) |
| `WeatherService` / `OpenMeteoWeatherService` | `URLSession.dataTaskPublisher` → status check → decode → map the WMO code to `WeatherSnapshot.Condition` | `nonisolated` (decoding runs on URLSession's queue) |
| `CurrentWeatherProvider` | Location `flatMap` weather, a **5 s timeout**, any error becomes `nil`, delivered on main | MainActor |
| `NoWeatherProvider` | Always `nil`, used when `-disableWeather` is passed | MainActor |

- **Privacy:** coordinates are rounded to 2 decimal places (about 1 km) before they leave the device, and they are not stored. Only the weather condition and temperature are saved in the entry.
- **UI tests:** `MoodJournalUITestCase` always passes `-disableWeather`, so no permission alert or network call can make a UI test flaky.
- **Concurrency story for the slides:** a Combine pipeline across three threads. CoreLocation is on main, the network and decoding are on URLSession's queue, and the result comes back on main, with `flatMap`, `timeout` and `replaceError`.

## Alternatives considered

- **A fixed city (Kyiv):** no permission prompt, but the data is wrong for anyone not in Kyiv, so "mood vs weather" would mean nothing.
- **A city chosen in Settings:** needs geocoding and the Settings screen, which is itself a stretch goal.
- **The repository fetches weather inside `add`:** keeps it all in Member 1's code, but mixes networking into storage, slows every save, and makes repository tests depend on network stubs.
- **`async/await` instead of Combine:** rejected for the same reasons as in ADR 003.

## Consequences

- One new permission prompt (`NSLocationWhenInUseUsageDescription`, set in the app target's build settings).
- Saving may wait up to 5 s for weather. Member 2 can save first and update the entry when weather arrives, or show a short progress state. That is Member 2's UX call.
- Nothing else depends on weather. If time runs out, the Log view model gets `NoWeatherProvider` and nothing else changes.
