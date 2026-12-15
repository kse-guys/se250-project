# ADR 002 — Visual direction: glossy "mood jar"

- Status: **Accepted.** Decided by Olesia (Member 2) on 2026-12-13.
- Related: [design §7](../specs/2026-12-13-log-screen-design.md), [ADR 006](006_uikit_dynamics_jar_and_theme_seam.md)

## Context

Member 1's code has no UI design: three placeholder tabs, no colors and no asset catalog. The Log screen is the first screen people see and the centre of the demo. Its look also sets the mood colors that History and Insights reuse.

Olesia collected references on Pinterest. They fall into two styles:

- **Glossy:** a glass jar with shiny mood balls dropping into it, soft light-blue background, white rounded cards (pins 1 and 2).
- **Flat cartoon:** pastel characters with faces, blush and stick arms (pins 3, 6, 7 and 8).

Pins 4 (3D character) and 5 (AI-generated image with broken text) were rejected as impossible to build without 3D or illustration assets.

## Decision

Use the **glossy** style:

- each entry is a glossy ball: a radial gradient, a white highlight and a face drawn with `CAShapeLayer`;
- today's balls sit in a glass jar;
- cards are white, with a 24 pt corner radius and a soft shadow;
- the background is `#EEF3FB` in light mode and `#0F1424` in dark mode;
- text uses system text styles only.

Mood colors: Awful purple, Bad blue, Okay teal, Good green, Great coral-red. Each has a light and a dark variant.

## Alternatives considered

### Flat cartoon characters

- **For:** matches most of the pins. Flat shapes are simpler to draw and recolour for Dark Mode, and characters could wear seasonal hats.
- **Against:** Olesia preferred the glossy look. Characters with arms do not collide convincingly as circles, so the jar would still need plain balls.

### Plain system form (emoji buttons, list)

- **For:** fastest to build.
- **Against:** "visually appealing" is part of the 8-point UI band, and this offers no demo moment.

## Consequences

**Good**

- A distinctive look and a strong demo moment (the ball drop).
- `MoodBallView` and `MoodLevel+Color` become shared components for History and Insights.

**Bad / costs**

- The gradient and highlight colors are `CGColor`s, which do not follow Dark Mode on their own. They must be resolved again on trait changes ([research](../research/2026-12-13-uikit-dynamics-research.md) item 11).
- More drawing code than a system form.
- We take ideas from the pins, not copies. Pins 7 and 8 are screenshots of a real app, and we do not reuse their characters.

## How we will check it

- View test: the ball colors change between light and dark trait collections.
- Manual check in both appearances and at the largest Dynamic Type size. Screenshots go in the README.
