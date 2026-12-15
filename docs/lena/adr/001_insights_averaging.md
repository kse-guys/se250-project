# ADR 001 — Weight period averages by calendar day

Implemented on `lena/insights` · 2026-12-14

## Context

A person can log several moods on the same day. The 7- and 30-day summaries should describe a typical logged day even when the number of entries varies from day to day. Each tag average describes the entries that carry that tag. [Team model decision](../../koalla05/adr/005_model_and_project_setup.md)

## Decision

- Group entries by local calendar day using the calendar passed into `InsightsCalculator`. The 7- and 30-day windows include today and the preceding 6 or 29 calendar days, up to the reference instant.
- Average the entries within each day, then average the days with at least one entry. Yesterday's moods of 1 and 5 give a daily mean of 3. With a mood of 5 today, the period mean is 4.
- Rank tags by the mean of their tagged entries over the 30-day window. An entry with two tags contributes once to each tag. Equal scores share a place and follow the model's tag order.

## Consequences

The chart uses the same daily means as the period averages and shows gaps for days without entries. A window without entries has no average. The calculator accepts a reference date and a calendar so tests can verify local-day boundaries and daylight-saving transitions with fixed fixtures. [Calculator](../../../MoodJournal/ViewModels/Insights/InsightsCalculator.swift) · [Tests](../../../MoodJournalTests/InsightsCalculatorTests.swift)
