# ADR 006 — UIKit Dynamics for the jar, with a theme seam (Strategy)

- Status: **Accepted.** Decided by Olesia (animations list and seasonal themes) and the builder (technique) on 2026-12-13.
- Related: [ADR 002](002_glossy_mood_jar_visual_direction.md), [research](../research/2026-12-13-uikit-dynamics-research.md), [design §5.4, §6 and §7](../specs/2026-12-13-log-screen-design.md)

## Context

- Animation 1 needs balls that fall, bounce off the jar walls and each other, and settle. Animation 6 needs balls that roll when the phone tilts.
- The team wants seasonal themes later. Member 1 offered a winter version where balls hang on a tree.
- Lecture 3_1 recommends layers (GPU) for visual effects.

## Decision

1. **Physics uses UIKit Dynamics**: `UIDynamicAnimator`, gravity, one collision behavior for all balls, and `UIDynamicItemBehavior` (elasticity ≈ 0.35, resistance ≈ 0.4, no rotation). It is built into UIKit, with no third-party library.
2. **The collision boundary is a set of line segments, not the drawn path.** The research found that an open or concave `UIBezierPath` boundary is treated as closed. This comes from community reports, not Apple docs, so the jar boundary is **prototyped first** in the plan. Balls use `collisionBoundsType = .ellipse` and spawn above the jar mouth.
3. **Drawing uses layers.** The jar uses `CAShapeLayer`, and the balls use `CAGradientLayer(.radial)` plus shape layers for the faces.
4. **Theme seam (Strategy pattern):**
   ```swift
   @MainActor protocol MoodContainerView: UIView {
       func apply(_ update: JarUpdate, reduceMotion: Bool)
       func setTilt(_ gravity: CGVector)
   }
   ```
   `JarView` is the first implementation. A winter tree would be a second one. `SceneDelegate` chooses which container to use, and no view model changes.
5. **Memory.** Behavior `action` closures capture `[weak self]`. Delegates stay weak, as UIKit declares them. A removed ball is taken out of every behavior before `removeFromSuperview()`.

## Alternatives considered

### Hand-written animation along a fixed path (`UIView.animate` with keyframes)

- **For:** predictable.
- **Against:** no real bouncing between balls and no tilt, so it looks scripted.

### SpriteKit scene inside the view

- **For:** a stronger physics engine.
- **Against:** a second framework for one view, and the course is about UIKit. Accessibility and Dark Mode would need to be bridged.

### No theme seam (build the jar directly into the view controller)

- **Against:** the winter theme would then require editing Member 2's view controller, which means merge conflicts and tight coupling.

## Consequences

**Good**

- A convincing, native effect with a technical story for the presentation.
- Other members can add themes without touching the Today screen.

**Bad / costs**

- The physics needs tuning.
- The segment boundary approach is unverified until prototyped.
- Tilt does not work in the Simulator, so it can only be demoed on a device.

## How we will check it

- Prototype task first: balls land inside an open-top jar and do not escape.
- A view test checks that the Reduce Motion path adds no behaviors.
- `assertDeallocated` on `JarView` after an update has been applied.
