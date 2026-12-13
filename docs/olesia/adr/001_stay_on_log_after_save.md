# ADR 001 — After saving, stay on Log and confirm in place; edit in a sheet

- Status: **Accepted.** Decided by Olesia (Member 2) on 2026-12-13.
- Related: [design §5.1](../specs/2026-12-13-log-screen-design.md), [ADR 005](005_jar_driven_by_data_deferred_while_hidden.md)

## Context

When the user saves a new mood entry, the app must show the save worked. The rubric gives 8 points for UI "adhering to HIG". The Log screen is also the main live-demo moment.

## Decision

- **New entry:** the user stays on the Log tab. The form closes, the new ball drops into the jar, and a success haptic plays. The app does not switch tabs.
- **Edit:** the same form opens as a sheet. Save updates the entry and closes the sheet. The user is back where they started (History or Today).

## Alternatives considered

### Switch to the History tab after Save

- **For:** the new entry is visible at the top of the list.
- **Against:**
  - The app changes tab without the user asking. HIG: tab bars are for the user to navigate; the app should not switch tabs on its own.
  - The Log screen would need access to the tab bar, which belongs to Member 4's app shell. That couples two members' code and costs architecture points.

### Stay on Log plus a "Saved · View in History" banner

- **For:** gives the user an optional jump to History; looks good in a demo.
- **Against:** iOS has no system banner, so it is custom UI. Possible polish later; it is not needed for the decision.

## Consequences

**Good**

- Confirmation happens where the action happened (HIG feedback guidance), the same way Health → State of Mind works.
- No dependency on the app shell.
- One rule to test: after a successful save the form closes and the entry exists.

**Bad / costs**

- The user does not see the full list right away. The jar and the latest-entry card show the result instead.

## How we will check it

- `LogMoodViewModel` test: a successful save emits `didFinish`.
- UI test: log a mood; the form closes, the jar has one ball, and the latest card shows the entry.
