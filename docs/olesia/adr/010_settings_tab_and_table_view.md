# ADR 010 — Settings is a 4th tab, built as an inset-grouped table view

- Status: **Accepted.** Decided by Olesia (Member 2) on 2026-12-13.
- Related: [Settings design §4–§5.1](../specs/2026-12-13-settings-design.md), [ADR 009](009_scene_delegate_wiring.md)

## Context

The roadmap lists a Settings screen (stretch): reminder time and delete all data. Olesia added a jar-theme picker and a "Load demo data" button. The screen must follow HIG, and it touches the app shell owned by Member 4.

## Decision

- **Placement:** a 4th tab "Settings" (SF Symbol `gearshape`, id `nav.settings`). This extends ADR 009, and Member 4 is told.
- **UI:** `UITableView(style: .insetGrouped)` with `UITableViewDiffableDataSource`. The rows are built from `SettingsViewModel.state`, so rows that appear or disappear animate: the Time row, the denied footer, the theme section.

## Alternatives considered

- **A gear button on Today:** keeps the tab bar untouched, but is less visible. Olesia preferred an always-visible tab.
- **A `UICollectionView` list:** same look, more boilerplate, no gain for about 6 rows.
- **Custom glossy cards:** match Log, but every control and accessibility behaviour would be hand-made. HIG prefers settings that look like settings.

## Consequences

- The screen looks like system Settings. Dynamic Type and VoiceOver come with system cells, and the screen shows UIKit table views.
- Member 4's tab bar gets a 4th item.

## How we will check it

- `SettingsViewControllerTests`: the Time row appears only when the reminder is on; the identifiers are present.
- UI test: `nav.settings` opens the screen.
