# ADR 007 — Haptics, Reduce Motion and tilt behind protocols

- Status: **Accepted.** Builder's call on 2026-12-13. Confirmed by Olesia on 2026-12-13.
- Related: [design §5.2 and §6](../specs/2026-12-13-log-screen-design.md), [research](../research/2026-12-13-uikit-dynamics-research.md) items 5–9

## Context

The animations use device and system features:

- haptics through `UIFeedbackGenerator`;
- the Reduce Motion setting through `UIAccessibility`;
- device gravity through `CMMotionManager`.

Tests cannot control these. Reduce Motion cannot be toggled from a unit test, and CoreMotion has no data in the Simulator. The rubric rewards testability, and lectures 1_2 and 1_4 teach protocols and injection.

## Decision

Three small protocols, injected into **view controllers and views** (these are presentation effects, so view models do not need them):

| Protocol | Real implementation | Test or UI-test implementation |
| --- | --- | --- |
| `HapticsPlaying` | `UIKitHaptics` (`UINotificationFeedbackGenerator(view:)` etc., iOS 17.5+) | `SpyHaptics` (records calls) |
| `MotionPreferences` | Reads `UIAccessibility.isReduceMotionEnabled` and observes its change notification | `FixedMotionPreferences(reduceMotion:)` |
| `TiltProviding` | `CoreMotionTiltProvider` (`deviceMotion.gravity` on `.main`, ~30 Hz, dead-band) | `NoTiltProvider`, `FakeTiltProvider` |

Each type is `final`, and each real implementation owns its system object. There is one `CMMotionManager` per app, and it is created in `SceneDelegate`.

## Alternatives considered

### Call UIKit and CoreMotion directly in the views

- **For:** less code.
- **Against:** the Reduce Motion fallback and haptics cannot be tested, and tilt would start in unit tests.

### Put these in the view models

- **Against:** they are visual effects, not business rules. They would pull UIKit types (`CGVector`) toward the view models.

## Consequences

**Good**

- The Reduce Motion path, haptics and tilt handling are all covered by view tests.
- UI tests run without motion or haptics side effects.

**Bad / costs**

- Three extra small files.

## How we will check it

- View tests:
  - with `FixedMotionPreferences(reduceMotion: true)`, the jar adds no physics;
  - `SpyHaptics` records `.success` after a save.
- Tilt updates stop in `viewWillDisappear`, verified with the fake provider.
