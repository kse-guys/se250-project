# ADR 016 — Weather sky animation with CAEmitterLayer; glossy SF Symbols instead of 3D art

- Status: **Accepted.** Decided by Olesia (look) and the builder (technique) on 2026-12-13.
- Related: [ADR 002](002_glossy_mood_jar_visual_direction.md), [ADR 007](007_presentation_effects_behind_protocols.md), [Mood & Weather design §4.3](../specs/2026-12-13-mood-weather-design.md)

## Context

The reference uses 3D cloud and sun illustrations with falling rain. We have no illustrator and no 3D assets. Lecture 3_1 recommends layers and Core Animation for visual effects, because they render on the GPU.

## Decision

- **Icons:** SF Symbols (`sun.max.fill`, `cloud.fill`, `cloud.rain.fill`, `snowflake`, `cloud.fog.fill`, `cloud.bolt.rain.fill`) used as a **mask over a radial `CAGradientLayer`**. This is the same glossy treatment as the mood balls, so the screen matches the Log style.
- **Sky:** `WeatherSkyView` uses a `CAEmitterLayer`:
  - rain drops, snowflakes and fog wisps as particles;
  - storm adds a flash keyframe;
  - clear and cloudy use slow `CABasicAnimation`s (rotating rays, a drifting cloud).
- **Performance:** only the visible page animates. Off-screen pages set `birthRate = 0`.
- **Reduce Motion** (`MotionPreferences`, ADR 007): no particles and no animations, so the page is static.

## Alternatives considered

- **Lottie or 3D assets:** a third-party library plus assets we don't have, against the no-dependency rule.
- **Static icons only:** loses the "animated sky" that makes the reference appealing.

## Consequences

- An animated, native look with no assets, consistent with the glossy style.
- Emitter tuning takes trial and error.

## How we will check it

- View test: with Reduce Motion on, every emitter's `birthRate` is 0 and no animation keys are present.
- View test: only the visible page's emitter is running.
