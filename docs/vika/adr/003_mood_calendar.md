# ADR 003 — Mood calendar in History

- Status: **Accepted** by Vika on 2026-12-14.

## Context

The stretch item from the [work distribution](../../WORK_DISTRIBUTION.md) is a mood calendar in History (the idea comes from the Pinterest reference): a month at a glance, where every day shows how it felt. The list with search and filter must stay as it is.

## Decision

1. **A second view mode, not a new tab.** A `UISegmentedControl` "List | Calendar" sits in History's navigation bar (`history.mode`). `HistoryViewController` embeds `MoodCalendarViewController` as a child and shows it over the list. The list is hidden, not only covered, so VoiceOver cannot reach it.
2. **Search and the tag filter belong to the list.** In calendar mode the search bar and the filter button leave the navigation bar, and the calendar shows every entry. Switching back brings them back with the same query and tags.
3. **One mood per day: the average, rounded to a face.** `MoodCalendar.month(containing:entries:calendar:now:)` is a pure function: it averages the day's entries (`MoodLevel` raw values) and rounds the average to the nearest mood for the ball's colour and face. The month summary ("14 days logged · average Okay") averages the daily averages, so a day with five entries counts as much as a day with one.
4. **The calendar follows the user's region.** The first weekday, the weekday names, the month title (`yMMMM`) and the time zone come from the injected `Calendar`, like the week sections in the list (ADR 001).
5. **Navigation.** Chevron buttons move by month; "Next month" is disabled on the current month, because the future has no entries. Future days are disabled. The current month opens with today selected; another month opens with nothing selected and the hint "Tap a day to see its entries."
6. **A day's entries reuse the list's cell.** Below the grid the selected day's entries are listed with `HistoryEntryCell`, newest first, under the full date. Tapping one opens `makeEntryForm(.edit(entry))`, the same form as the list and Log (Olesia's ADR 009).
7. **Accessibility.** Each day is one button: the label is the full date ("Today, Monday, 14 December 2026"), the value is "Good, 2 entries" or "No entries", and the selected day has the Selected trait. The weekday row is hidden from VoiceOver because every day reads its full date. Text never shrinks to fit; the weekday names wrap at large text sizes (the accessibility audit found clipped text when they truncated).
8. **State.** `MoodCalendarViewModel` combines the repository's entries and load outcome, the month offset with the picked day, and day changes into one `MoodCalendarState` (loading, read error, month; selected day and entries; whether "Next month" is enabled). It has no UIKit.

## Rejected

- **A separate Calendar tab.** The roadmap has four tabs; the calendar is another way to look at the same history.
- **Applying search and tags to the calendar.** A grid with holes from a filter reads as "no entries that day", which is wrong. The list is the place for finding entries.
- **The most common mood of the day instead of the average.** It is undefined on ties and hides a day that went from Great to Awful.
- **`UICalendarView` with decorations.** Its decorations are small marks under the day number, so the mood ball would be too small to read, and we would not control the layout or each day's VoiceOver text. Our own grid reuses `MoodBallView`.

## Consequences

- `MoodCalendarTests` checks the month layout (blank days, first weekday), daily and monthly averages, today and future days, and the view model's navigation, selection, read error, refresh on edits and day changes, and deallocation.
- `HistoryViewControllerTests` checks the mode switch (search and filter hidden and back), the day's accessibility value, month navigation, picking a day and opening the editor.
- `HistoryUITests.testCalendarShowsMoodsByDayAndOpensADaysEntry` runs the flow with demo data and the accessibility audit.
