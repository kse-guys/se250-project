# ADR 012 — Jar themes: one registry, a picker shown only when there is a choice

- Status: **Accepted.** Decided by Olesia (picker) and the builder (registry) on 2026-12-13.
- Related: [ADR 006](006_uikit_dynamics_jar_and_theme_seam.md), [Settings design §10.4](../specs/2026-12-13-settings-design.md)

## Context

The team wants seasonal jar themes, and Member 1 is building a winter one. ADR 006 already has the seam: `MoodContainerView`. We need a place where themes are listed, chosen and remembered.

## Decision

- **Registry:** `JarThemes.all: [JarThemeOption]`, where each option has `id`, `title` and `makeContainer`. It starts with `classic`, and Member 1 adds `winter`.
- **Remembering the choice:** `ThemeStore`, a protocol backed by `UserDefaults`. An unknown id falls back to `classic`.
- **Picker:** the Settings theme section appears only when `JarThemes.all.count >= 2`. The view model sees only `ThemeRow` (id and title), with no UIKit.
- **Switching:** `TodayViewController.setContainer(_:)` swaps the container and calls `setBalls(state.balls)`. View models do not change.

## Alternatives considered

- **Hard-code the theme in `SceneDelegate`:** every new theme would need edits in several places.
- **Always show the picker:** with one theme it is a dead control.

## Consequences

- Adding a theme takes one line in the registry plus its container view.

## How we will check it

- View model tests: the theme section is hidden with 1 theme and shown with 2; a selection is persisted.
- Today view controller test: `setContainer` re-places the current balls.
