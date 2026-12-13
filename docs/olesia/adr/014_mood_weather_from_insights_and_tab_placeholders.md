# ADR 014 — Mood & Weather opens from Insights; every unbuilt tab gets a placeholder

- Status: **Accepted.** Decided by Olesia (Member 2) on 2026-12-13.
- Related: [Mood & Weather design](../specs/2026-12-13-mood-weather-design.md), [ADR 009](009_scene_delegate_wiring.md), [request to Lena](../requests/2026-12-13-insights-weather-entry.md)

## Context

"Mood vs weather" is a roadmap stretch item that nobody had claimed, and Olesia took it. It is about patterns, which belong to Insights (Member 4). The History, Insights and Settings screens do not exist yet, but the app should be navigable and the new screen testable now.

## Decision

- **Entry point:** a card "Mood & Weather ›" (`insights.moodWeather`) on Insights pushes the screen. The screen is built by an injected `MoodWeatherFactory = () -> UIViewController`, the same pattern as `EntryFormFactory`.
- **Placeholders:**
  - History: Member 1's `PlaceholderViewController`;
  - Insights: `InsightsPlaceholderViewController`, which already holds the real card;
  - Settings: a 4th tab placeholder (`nav.settings`).

  Each member replaces their placeholder. The only contract kept is the Insights card and its factory.

## Alternatives considered

- **A 5th tab:** the HIG maximum, and it would make a stretch feature a main section.
- **A section inside Insights:** no room for paging, and it would be Member 4's screen.
- **Waiting for the real screens:** the new screen could not be tested or demoed today.

## Consequences

- The app has 4 navigable tabs now.
- Members 3 and 4 swap placeholders without touching Member 2's code.
- Member 4 must keep the card when building Insights.

## How we will check it

- UI test: Insights → Mood & Weather opens. 4 tabs exist.
- `InsightsPlaceholderViewController` test: the card pushes the factory's view controller.
