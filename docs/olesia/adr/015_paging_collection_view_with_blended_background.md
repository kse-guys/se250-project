# ADR 015 — Mood & Weather pages: a paging collection view with a blended background

- Status: **Accepted.** Decided by Olesia (Member 2) on 2026-12-13.
- Related: [Mood & Weather design §3, §4.3](../specs/2026-12-13-mood-weather-design.md)

## Context

The visual reference (Dribbble "Sunny Cloudy Rain") has one page per weather, each with its own background colour. The screen shows 6 conditions and should feel like swiping through skies.

## Decision

- **Pages:** a `UICollectionView` with a horizontal flow layout, `isPagingEnabled`, and one full-width cell per condition, in the fixed order Clear, Cloudy, Rain, Snow, Fog, Storm.
- **Background:** `scrollViewDidScroll` computes `progress = offset / pageWidth` and blends the two neighbouring background colours with a pure `blend(a, b, t)` function, so the background flows continuously while the finger moves.
- **Selector:** a bottom selector row follows the progress. Tapping a condition scrolls to its page.

## Alternatives considered

- **`UIPageViewController`:** no continuous offset, so the colour jumps after the swipe.
- **Selector only, no swipe:** loses the defining interaction of the reference.

## Consequences

- Smooth, native-feeling paging, and the blend function is unit-testable.
- A little more synchronisation code: the view model holds `selectedIndex`, and the view drives it from the scroll position.

## How we will check it

- `blend` tests: the endpoints, the midpoint, and clamping.
- View tests: the selector follows a programmatic scroll, and tapping the selector scrolls.
