# Work distribution report

**Mood Journal**, SE250 final project. Team: Alla Kovalchuk, Olesia Mykhailyshyn, Vika Loziak, Olena (Lena) Popova.

The course grades each member in proportion to their contribution, and this report is the evidence. It lists what each member built and reviewed, with links to the pull requests, tests and design records. Following the team's agreement, it gives **no percentages**: the four members split the work by the same rule, and the evidence below shows how each one met it.

- **State as of:** 2026-12-15, `dev` at `4bdc07e`. Open PRs #8 and #9 are listed separately.
- **Sources:** the GitHub pull requests and reviews; `git log` and `git blame` on `dev`; the ADRs in `docs/<member>/adr/`; [WORK_DISTRIBUTION.md](WORK_DISTRIBUTION.md), the live status table.

## How the work was split

The team agreed on one rule on 2026-12-13 (see [WORK_DISTRIBUTION.md](WORK_DISTRIBUTION.md#how-we-keep-contributions-equal)). Each member owns:
1. **one main vertical slice**: a layer or a screen, with its view model, unit tests and UI tests;
2. **one cross-cutting job** for the whole app;
3. **one stretch or polish item**;
4. **2–3 slides** about their own part.

In addition, each member reviews at least one other member's PR. Every PR into `dev` needed one approving review from another member before its author merged it.

## Summary

| | Alla | Olesia | Vika | Lena |
| --- | --- | --- | --- | --- |
| **Main slice** | Data layer: model, JSON repository on a background queue, Combine publishers, launch flags, weather fetch | Log tab: mood jar with physics, mood picker, entry form (new and edit), animations, shared mood balls and colours | History tab: entries by week, swipe to delete, debounced search, tag filter, edit through the shared form | Insights tab: 7- and 30-day averages, streak, custom chart, tag podium |
| **Cross-cutting job** | Leak-check tools, CI, UI test base; app-wide leak check; persistence UI tests | Accessibility audits (Dark Mode, Dynamic Type, VoiceOver); tab placeholders; scene wiring | History UI tests; bug bash on a real iPhone *(open)* | App shell: shared repository wiring, tab bar, cross-tab tests |
| **Stretch / polish** | Jar and ball visuals; presentation demo data with weather | Mood & Weather screen; Settings design handed to Lena | Mood calendar in History | Settings tab and daily reminder |
| **PRs authored** | [#1](https://github.com/kse-guys/se250-project/pull/1), [#3](https://github.com/kse-guys/se250-project/pull/3); open: [#8](https://github.com/kse-guys/se250-project/pull/8), [#9](https://github.com/kse-guys/se250-project/pull/9) | [#2](https://github.com/kse-guys/se250-project/pull/2) | [#5](https://github.com/kse-guys/se250-project/pull/5), [#7](https://github.com/kse-guys/se250-project/pull/7) | [#4](https://github.com/kse-guys/se250-project/pull/4), [#6](https://github.com/kse-guys/se250-project/pull/6) |
| **PRs reviewed** | #2 (approved), #5 (comment) | #1, #6, #7 (approved), #5 (comment) | #3 (approved), #4 (changes requested, then approved) | #5 (approved) |
| **Tests on `dev`**¹ | 100 unit | 232 unit, 9 UI | 48 unit, 7 UI | 34 unit, 7 UI |
| **ADRs** | 7 ([folder](koalla05/adr/)) | 16 ([folder](olesia/adr/)) | 3 ([folder](vika/adr/)) | 2 ([folder](lena/adr/)) |
| **Slides** | Title, data layer, one decision, whole-app tests | Own slides; backup demo video *(open)* | Own slides | Own slides; merges the deck |

¹ Each `func test…` line is counted for the person who wrote it, according to `git blame` on `dev`. Total: 414 unit and 23 UI tests, 437 in all. After the open PRs #8 and #9, Alla has 109 unit and 1 UI test (10 added in #8; in #9, 1 UI test added and 1 placeholder test removed).

## Alla Kovalchuk (Member 1): data layer

**Main slice, [PR #1](https://github.com/kse-guys/se250-project/pull/1)** (merged 2026-12-13, reviewed by Olesia). Everything the screens are built on:
- **Model:** `MoodEntry`, `MoodLevel`, `MoodTag` and `WeatherSnapshot`.
- **Repository:** the `MoodRepository` contract, and `FileMoodRepository`. The repository saves JSON atomically on a private serial queue and publishes changes with Combine on the main queue.
- **Startup:**
  - Five load outcomes, so a corrupt file is kept, not overwritten.
  - Launch flags `-resetData`, `-seedDemoData` and `-disableWeather`, used by every UI test.
  - The deterministic demo seeder.
- **Weather:** CoreLocation, then Open-Meteo, with a timeout. The app works without weather.
- **Tools for the whole team:** `assertDeallocated` and `Lifecycle.logDeinit`, the memory-rules script in CI, the UI test base class, and `MockMoodRepository`.

**Polish and stretch:**
- **[PR #3](https://github.com/kse-guys/se250-project/pull/3)** (merged, reviewed by Vika): the jar's lid, neck and shoulders, and new ball faces. Today now fits between the title and the tab bar.
- **[PR #8](https://github.com/kse-guys/se250-project/pull/8)** (open, reviewer Olesia), presentation demo data:
  - weather on every entry and five entries today, as Olesia asked;
  - one fix in the Mood & Weather screen, found by its accessibility audit.

**Cross-cutting, [PR #9](https://github.com/kse-guys/se250-project/pull/9)** (open, reviewer Lena):
- **Leak check:** an app-wide `heap` check over every flow found one instance per tab and none left from closed screens.
- **Persistence:** a UI test checks that a logged entry survives a relaunch.
- **Results:** in [LEAK_CHECK.md](koalla05/LEAK_CHECK.md). The Memory Graph screenshot is still to do.

**Design records:**
- 7 ADRs: MVVM, JSON persistence, GCD with Combine, the repository API, the model, MainActor isolation, and weather.
- [Work log](koalla05/AGENT_WORKLOG.md): 11 sessions, each recording what Alla did and what the AI agent did.

## Olesia Mykhailyshyn (Member 2): Log tab

**Main slice and stretch, [PR #2](https://github.com/kse-guys/se250-project/pull/2)** (merged 2026-12-13, reviewed by Alla). This is the largest PR in the project:
- **Today:** the mood jar driven by UIKit Dynamics and the mood picker.
- **Entry form:** one form for new and edited entries, which History reuses.
- **Shared look:** `Theme`, the mood colours and `MoodBallView`, used by History and Insights.
- **Effects:** haptics, tilt and Reduce Motion, behind protocols.
- **Mood & Weather screen** (stretch): paging animated skies, the mood-by-weather calculation and a temperature chart.

**Cross-cutting:**
- **Accessibility audits** (`performAccessibilityAudit`) of Log, the entry form and Mood & Weather, at the default and the largest text size.
- **Tab placeholders,** so every tab worked before the other screens existed.
- **`SceneDelegate` wiring.**
- **Coverage** recorded in [COVERAGE.md](olesia/COVERAGE.md): 97.3 % of the app target at merge.

**Design work for others:** ADRs 010–013 and the requests in [docs/olesia/requests](olesia/requests/):
- the Settings design, handed over to Lena;
- the reminder permission flow;
- a jar theme registry;
- the presentation demo data, which Alla built.

**Reviews:** approved #1, #6 and #7; commented on #5.

**Design records:** 16 ADRs. [Work log](olesia/AGENT_WORKLOG.md).

**Open:**
- #13, accessibility pass over the screens merged after #2;
- #22, the backup demo video.

## Vika Loziak (Member 3): History tab

**Main slice, [PR #5](https://github.com/kse-guys/se250-project/pull/5)** (merged 2026-12-14, reviewed by Lena, comments from Olesia and Alla):
- **Entries by week:** a diffable table keyed by entry id, so editing an entry reloads its row instead of replacing it.
- **Search:** a debounced search over notes, combined with a tag filter.
- **Delete and edit:** swipe to delete; tapping an entry opens it in the shared entry form.

**Stretch, [PR #7](https://github.com/kse-guys/se250-project/pull/7)** (merged 2026-12-14, reviewed by Olesia): a List/Calendar switch with monthly mood averages, day selection and editing from the calendar.

**Tests and design records:**
- 48 unit and 7 UI tests, including an accessibility audit of History and the calendar at the default and the largest text size.
- 3 ADRs: the diffable table, search and filter, the calendar. [Plan](vika/PLAN.md).

**Reviews:** approved #3; on #4, requested changes first, then approved the fix.

**Open:** the bug bash on a real iPhone ([checklist](vika/BUG_BASH.md)).

## Olena (Lena) Popova (Member 4): Insights, Settings, app shell

**Main slice, [PR #4](https://github.com/kse-guys/se250-project/pull/4)** (merged 2026-12-14, reviewed by Vika after one round of requested changes):
- `InsightsCalculator`: 7- and 30-day averages weighted by day, and the logging streak.
- A custom-drawn seven-day chart.
- A tag podium with shared ranks for ties.
- The Mood & Weather entry point.
- Loading, empty and error states.

**Stretch and cross-cutting, [PR #6](https://github.com/kse-guys/se250-project/pull/6)** (merged 2026-12-14, reviewed by Olesia):
- **Settings tab:** a daily reminder with async/await notifications, plus Load demo data and Delete all data, both behind confirmations.
- **Repository:** `replaceAll`, added to the contract so loading demo data is a single atomic save.
- **App shell:** the shared tab bar and cross-tab UI tests showing Log, History and Insights stay in sync.
- **README:** started.

**Design records:** 2 ADRs, on averaging by day and atomic demo replacement. [Plan](lena/PLAN.md).

**Reviews:** approved #5.

**Open:**
- #20, the final README;
- merging the team's slide deck.

## Reviews

Every merged PR had an approving review from another member, and each author merged their own PR with a merge commit.

| PR | Author | Reviewed by |
| --- | --- | --- |
| #1 Data layer | Alla | Olesia ✅ |
| #2 Log tab | Olesia | Alla ✅ |
| #3 Jar visuals | Alla | Vika ✅ |
| #4 Insights | Lena | Vika (changes requested → ✅) |
| #5 History | Vika | Lena ✅; comments from Olesia and Alla |
| #6 Settings and app wiring | Lena | Olesia ✅ |
| #7 Mood calendar | Vika | Olesia ✅ |
| #8 Presentation demo data | Alla | Olesia *(open)* |
| #9 Leak check | Alla | Lena *(open)* |

## Size of each member's code (context only)

These are Swift lines added in each member's commits on `dev`, merges excluded. They show the size of the code, not the effort: a hard concurrency fix can be ten lines, and generated layout code can be hundreds. The team does not use them to divide the grade.

| | App code | Unit tests | UI tests | Commits |
| --- | --- | --- | --- | --- |
| Alla | 1,294 | 1,628 | 76 | 20 |
| Olesia | 4,028 | 3,391 | 198 | 17 |
| Vika | 1,326 | 955 | 279 | 3 |
| Lena | 1,239 | 583 | 240 | 7 |

The commit counts mostly show each member's habits: some squash their work into one commit per PR, while others commit in small steps.

## Use of AI assistants

Members used AI coding assistants. Each member keeps a log of which work was theirs and which was the assistant's: [Alla](koalla05/AGENT_WORKLOG.md), [Olesia](olesia/AGENT_WORKLOG.md), [Vika](vika/AGENT_WORKLOG.md), [Lena](lena/AGENT_WORKLOG.md). Every PR was merged by its own author after another member's review (see [Reviews](#reviews)).

## Team confirmation

Each member confirms that this report describes their contribution correctly. Corrections go in a PR that changes this file.

- [ ] Alla Kovalchuk
- [ ] Olesia Mykhailyshyn
- [ ] Vika Loziak
- [ ] Olena Popova
