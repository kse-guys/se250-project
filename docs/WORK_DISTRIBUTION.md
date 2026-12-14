# Work distribution and status

The single place where the team records who owns what and what is done. It is the source for the work distribution report the course requires, because each grade is proportional to the contribution.

**How to update it:** when your PR is merged into `dev`, move your row to ✅ and add the PR link in the same PR. Keep one row per piece of work. Plans, decisions and session logs stay in your own `docs/<name>/` folder.

Last updated: 2026-12-15 · Based on the git roadmap (`docs/Mood Journal roadmap.md`) and the agreements made in the team chat on 2026-12-13.

## How we keep contributions equal

Each member owns:
- **one main vertical slice**: a screen or layer, its view model, its unit tests and its UI tests;
- **one cross-cutting job** for the whole app;
- **one stretch or polish item**;
- **2–3 slides** about their own part: what they built, one technical decision, and its tests.

Every member reviews at least one other member's PR, and merges their own PR after one review (git roadmap).

## Proposed contribution plan

This plan still needs the team to confirm it in the chat.

| | Main slice | Cross-cutting job | Stretch / polish | Presentation |
| --- | --- | --- | --- | --- |
| **Alla** (Member 1) | Data layer: model, JSON repository on a background queue, Combine, launch flags, weather fetch ✅ | App-wide leak check (Memory Graph + `assertDeallocated` per screen); persistence UI tests (an entry survives a relaunch, delete stays deleted) | Presentation demo data with weather and a full "today" ([request](olesia/requests/2026-12-13-presentation-demo-data.md)); winter jar theme | Her 2–3 slides; **work distribution report** |
| **Olesia** (Member 2) | Log tab: mood jar with physics, entry form for new and edited entries, 9 animations, shared `MoodBallView` and mood colours | Dark Mode / Dynamic Type / VoiceOver pass; tab placeholders so every tab is navigable | **Mood & Weather** screen (opens from Insights); Settings design handed to Lena | Her 2–3 slides; scripted backup demo video |
| **Vika** (Member 3) | History tab: entries by week (diffable data source), swipe to delete, search with debounce, tag filter, edit through `makeEntryForm` | Bug bash on a real iPhone across all tabs; History UI tests | Optional: a mood calendar view in History (idea from the Pinterest reference) | Her 2–3 slides |
| **Lena** (Member 4) | Insights tab: `InsightsCalculator` (7/30-day averages, best and worst tags, streak) and a custom-drawn chart; keep the "Mood & Weather" card ([request](olesia/requests/2026-12-13-insights-weather-entry.md)) | App shell: shared repository wiring, recovery notice and cross-tab integration tests | Settings tab and daily reminder ([handover](olesia/requests/2026-12-13-settings-handover.md), design ready) | Her 2–3 slides; merges the deck; **README** |

**Balance check:**
- Alla's main slice is already merged, so her remaining work is the cross-cutting and demo items.
- Lena has the most open items: Insights, the shell and Settings. If that is too much, Settings or the README can move to Alla, since Alla's data layer is done.
- The team decides this in the chat.

## Work items

Status: ✅ merged · 🟡 in progress · ⬜ not started

| # | Work | Owner | Status | PR | Notes |
| --- | --- | --- | --- | --- | --- |
| 1 | Model (`MoodEntry`, `MoodLevel`, `MoodTag`, `WeatherSnapshot`) | Alla | ✅ | [#1](https://github.com/kse-guys/se250-project/pull/1) | |
| 2 | `MoodRepository` + JSON file store (background serial queue, Combine) | Alla | ✅ | [#1](https://github.com/kse-guys/se250-project/pull/1) | ADRs in `docs/koalla05/adr` |
| 3 | Demo data and launch flags (`-seedDemoData`, `-resetData`, `-disableWeather`) | Alla | ✅ | [#1](https://github.com/kse-guys/se250-project/pull/1) | |
| 4 | Weather fetch (location + Open-Meteo) | Alla | ✅ | [#1](https://github.com/kse-guys/se250-project/pull/1) | |
| 5 | Leak-check tools, CI, UI test base class | Alla | ✅ | [#1](https://github.com/kse-guys/se250-project/pull/1) | |
| 6 | Presentation demo data (weather on every entry, 5 entries today) | Alla | ✅ | [#8](https://github.com/kse-guys/se250-project/pull/8) | [Request](olesia/requests/2026-12-13-presentation-demo-data.md). `PresentationDemoData` wraps the seeder; used by `-seedDemoData` and Settings → Load demo data. The mood-by-weather calculation itself is in #11 |
| 7 | Winter theme for the jar (`MoodContainerView`) | Alla | ⬜ | | Depends on #8 |
| 8 | Log tab: mood jar, mood picker, entry form (new + edit), animations | Olesia | ✅ | [#2](https://github.com/kse-guys/se250-project/pull/2) | Design: `docs/olesia/specs/2026-12-13-log-screen-design.md`, ADRs 001–009 |
| 9 | Mood colours and `MoodBallView`, shared with History and Insights | Olesia | ✅ | [#2](https://github.com/kse-guys/se250-project/pull/2) | Part of #8 |
| 10 | Settings tab: daily reminder, load demo data, delete all data | Lena | ✅ | [#6](https://github.com/kse-guys/se250-project/pull/6) | [Plan](lena/PLAN.md) |
| 11 | Mood & Weather screen (stretch), opened from Insights | Olesia | ✅ | [#2](https://github.com/kse-guys/se250-project/pull/2) | Design: `docs/olesia/specs/2026-12-13-mood-weather-design.md`, ADRs 014–016 |
| 12 | Tab placeholders (History, Insights with the Mood & Weather card, Settings) | Olesia | ✅ | [#2](https://github.com/kse-guys/se250-project/pull/2) | Members replace their own placeholder |
| 13 | Dark Mode / Dynamic Type / VoiceOver pass | Olesia | ⬜ | | Log, entry form and the Mood & Weather empty state audited (`performAccessibilityAudit`); Mood & Weather with data and other screens after merge |
| 14 | History tab (by week, delete, search, tag filter, edit via `makeEntryForm`) | Vika | ✅ | [#5](https://github.com/kse-guys/se250-project/pull/5) | [Plan](vika/PLAN.md) · ADRs in `docs/vika/adr` · [Worklog](vika/AGENT_WORKLOG.md) |
| 15 | History UI tests; bug bash on a real iPhone | Vika | 🟡 | [#5](https://github.com/kse-guys/se250-project/pull/5) | History unit, controller and UI tests are done (with #14). The bug bash on a real iPhone is still to do: [checklist](vika/BUG_BASH.md). Stretch done: the mood calendar in History, merged in [#7](https://github.com/kse-guys/se250-project/pull/7) ([ADR 003](vika/adr/003_mood_calendar.md)) |
| 16 | Insights tab (7/30-day averages, chart, streak, tag podium, Mood & Weather card) | Lena | ✅ | [#4](https://github.com/kse-guys/se250-project/pull/4) | [Plan](lena/PLAN.md) · [Test results](lena/AGENT_WORKLOG.md) |
| 17 | App shell (shared repository wiring, recovery notice, cross-tab integration) | Lena | ✅ | [#6](https://github.com/kse-guys/se250-project/pull/6) | Shared tab bar and repository; cross-tab UI tests in `AppShellUITests`. [Plan](lena/PLAN.md) |
| 18 | App-wide leak check, persistence UI tests | Alla | 🟡 | [#9](https://github.com/kse-guys/se250-project/pull/9) | Deallocation tests for every screen, `heap` run over every flow, and a relaunch UI test: [LEAK_CHECK](koalla05/LEAK_CHECK.md). Left: the Memory Graph screenshot from Xcode |
| 19 | Slides: 2–3 per member; deck merge | Everyone / Lena | 🟡 | | Alla's slides are done: a title slide (project and team), the data layer architecture, one technical decision (the concurrency race our test caught) and a whole-app tests slide. The tests slide has placeholders for History, Insights, Settings, the final test count and coverage. Content draft: `docs/koalla05/SLIDES.md` |
| 20 | README | Lena | ⬜ | | |
| 21 | Work distribution report | Alla | ✅ | [#9](https://github.com/kse-guys/se250-project/pull/9) | [Report](WORK_DISTRIBUTION_REPORT.md), built from this file, the PRs, reviews and `git blame`. Each member ticks their name to confirm |
| 22 | Scripted backup demo video | Olesia | ⬜ | | After all screens are merged |
| 23 | Log tab polish: jar with lid, neck and shoulders, new ball faces; Today fits between the title and the tab bar | Alla | ✅ | [#3](https://github.com/kse-guys/se250-project/pull/3) | Drawing only, so jar physics and capacity are unchanged. Reviewer: Olesia. Checked against the HIG and Apple's accessibility audit |
