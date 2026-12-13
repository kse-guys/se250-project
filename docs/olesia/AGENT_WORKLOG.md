# Agent worklog — Member 2 (Olesia)

This log covers every session where I used an AI agent on my part of the project. For each session it records what I asked, what I discussed and decided, what the agent produced, and how I checked the result. The work report can use it to credit each part correctly.

Agent: Claude Code (Claude Opus 5.5) in the VS Code extension.

---

## Session 1 — 2026-12-13 — Understanding the project, reviewing PR #1, designing the Log screen

**Goal:** understand the final-project requirements and our roadmap, review Alla's data-layer PR, and design my part (the Log screen) before writing any code.

### What I did and decided

1. **Requirements.** I asked the agent to explain the course brief (`Final Project.pdf`) and our roadmap. We went through the rubric (5 × 8 points), the 50% coverage rule, peer review and the work-distribution report. I asked the agent to explain how UIKit works (view hierarchy, view controller lifecycle, Auto Layout, target-action, delegates) and what MVVM + Combine means in our project, until I understood it.
2. **Review of PR #1 (Alla, data layer).**
   - The agent cloned the repo, ran the tests locally (97 unit + 1 UI test passed, 96.63% coverage) and read the code with me.
   - I chose two review comments to post: the file protection level (`.completeFileProtection`) and the mock not modelling the "still loading" state. I also asked a scope question about `InsightsCalculator` and the daily reminder.
   - I approved the PR. Alla fixed both comments and merged it with a merge commit, as I had asked the team.
3. **Branching.** I discussed with the agent whether to branch from Alla's branch or wait. After the merge I branched `olesia/log-screen` from `dev`.
4. **Scope.** We agreed in the team chat that I also take the Settings screen with the daily reminder (Alla handed it over) and the Mood vs weather screen (Alla does the backend). The agent proposed doing my parts one at a time, one PR each, starting with Log.
5. **Design decisions. Each option was shown with trade-offs, and I chose:**
   - After Save, stay on Log and confirm in place. I rejected switching to History because of HIG and coupling with the app shell → [ADR 001](adr/001_stay_on_log_after_save.md).
   - Visual direction:
     - I collected Pinterest references myself.
     - The agent analysed which ones can be built in UIKit (a 3D character and an AI-generated image were rejected).
     - I chose the glossy "mood jar" over flat cartoon characters → [ADR 002](adr/002_glossy_mood_jar_visual_direction.md).
   - Animations: I asked for all nine animations from the list, not only the required ones.
   - Architecture: two view models plus a form factory. I rejected one big view model, and a coordinator for now → [ADR 003](adr/003_two_view_models_and_entry_form_factory.md), [ADR 004](adr/004_single_state_struct_per_view_model.md).
   - I asked that every decision be recorded as an ADR, like Alla's, and that the work distribution and progress live in git ([`../WORK_DISTRIBUTION.md`](../WORK_DISTRIBUTION.md)).
6. **Course alignment.**
   - I asked that the code follow what the lecturer teaches.
   - The agent had a sub-agent read all 9 lecture PDFs. The rules we follow are in the plan's Global Constraints: `final` classes, protocols plus constructor injection, UI in code, and the lecture-style tests.
   - It also listed the topics the lectures do not cover (MVVM, Combine, ARC), where we follow Apple's documentation instead.
7. **Review of the design.**
   - A fresh reviewer agent read the design document as a builder would and found four gaps.
   - Three were technical, and the agent settled them as ADRs 005, 007 and 008. I confirmed all three.
   - The fourth (changing `SceneDelegate`) involved other members, so I decided it myself → [ADR 009](adr/009_scene_delegate_wiring.md).
8. **API research.**
   - Two research agents checked the Apple APIs against the SDK headers and documentation before any code was written: UIKit Dynamics, CoreMotion, haptics, sheets, and UserNotifications for the next screen.
   - Key finding: a jar-shaped collision path does not work as one bezier path, so the jar uses line segments. This is prototyped first ([research](research/2026-12-13-uikit-dynamics-research.md)).
9. **Prototype.**
   - I asked to see the design. The agent built an interactive browser mockup of the Today jar and the form, and I tried it.
   - When the form did not open where I tapped, the agent made balls inside the jar tappable as well and clarified the instructions.

### What the agent produced

- [Design document](specs/2026-12-13-log-screen-design.md), approved by me.
- [ADRs 001–009](adr/README.md).
- [Research notes](research/).
- [Implementation plan](PLAN.md): 12 tasks, each with tests first and its own commit.
- [`WORK_DISTRIBUTION.md`](../WORK_DISTRIBUTION.md).
- Lecture guidance notes (kept outside the repo).

### How it was checked

- Alla's PR: I read the test run output and the coverage report myself.
- Design: an independent reviewer agent, plus my own reading of the document and the mockup.
- API claims: compiled against the iOS SDK by the research agent. Claims Apple does not document are marked as unverified in the research notes and scheduled for an early check.


---

## Session 2 — 2026-12-13 — Implementation

**Goal:** build the whole Log tab, the shared components and the Mood & Weather screen from the plan, with tests first and a review after every task.

### What I did and decided

1. **How the work ran.** I chose subagent-driven execution from the plan: one agent implements one task, another reviews it, and a controller agent tracks what is done. I asked for two things to save time:
   - **Parallel lanes.** The Mood & Weather tasks (W1–W4) ran in a separate working copy at the same time as the Log tasks, and the files were merged into the main tree once the Log lane reached a safe point.
   - **No commits.** I set the rule that no agent commits, stages or pushes. I commit myself, so I can read every change before it goes into history. The agents only tick the plan and write down the commit message they would have used.
2. **I approved the Mood & Weather design** during the session, so the plan was amended with tasks W1–W5 and I decided where they run in the order.
3. **What was built** (all uncommitted in the working tree, one plan task at a time, tests first):
   - Visual base: theme, mood colours, glossy `MoodBallView`.
   - Pure logic: jar diff and merge rules, `TodayViewModel`, `LogMoodViewModel`, and the mood-by-weather calculator and view model.
   - Presentation services behind protocols: haptics, Reduce Motion, tilt.
   - The physics jar (UIKit Dynamics with wall segments), mood picker, tag chips, latest-entry card, Today screen, entry form with discard confirmation and the form factory.
   - The Mood & Weather screen: animated skies, glossy symbols, temperature chart.
   - Tab placeholders, the Insights card, the `SceneDelegate` wiring, then shimmer and accessibility polish.
4. **Review findings that were fixed.** Every task had a review, and I asked that real problems are fixed, not parked. The important ones:
   - The physics freeze race: a scheduled freeze could freeze a ball that had just been dropped.
   - Floating balls: removing a ball from a settled pile left the others hanging in the air.
   - The form stuck on cancel-while-saving: Cancel or a swipe during Save opened the discard sheet and left the form half-dismissed.
   - Dynamic Type on the weather screen: the big value label and the chart axis labels did not scale, and the layout broke on a small phone with huge text.
   - VoiceOver stale label: toggling Reduce Motion while Today was hidden replaced the jar's label with an out-of-date ball list.
   - Card ball stretch: the mood ball on the latest-entry card was stretched by its stack view.
   - Smaller ones: colours that did not refresh when switching Dark Mode, and the Reduce Motion path of the jar.
   Smaller review notes were deferred on purpose.
   - I asked for a small in-app appearance button; the app follows the system by default, and Today has a System / Light / Dark menu.
   - The tower bug, which I found myself in the simulator: when I logged moods one at a time, the balls stacked into a vertical tower. The cause was that every lone drop reused the same spawn point with no sideways velocity. The fix gives each drop a random sideways offset and a small nudge, and a regression test drops 5 balls one at a time.
5. **Final checks, done by an agent and read by me.**
   - The final whole-branch review found 4 more issues — entry lost on swipe-down during save, Mood & Weather pages misaligned after rotation, tilt running under the form, an untested midnight rollover — all fixed with tests.
   - Full suite: **314 unit tests and 9 UI tests, 0 failures**; `scripts/check-memory-rules.sh` is clean.
   - Coverage ([`COVERAGE.md`](COVERAGE.md), measured before the final fix wave): **97.4 %** on my files (view models 98.7 %, views 98.0 %) and 97.3 % on the whole app.
   - Leak check ([`LEAK_CHECK.md`](../koalla05/LEAK_CHECK.md)): the agents cannot open Xcode's Memory Graph, so they ran a scripted UI flow (form opened and closed 5 times, 3 moods logged, Mood & Weather opened 3 times) and counted live objects with `heap`: no form, form view model or Mood & Weather object was left. `leaks` also reported 0 leaks, but it says the simulator app is "not debuggable", so I treat that as weak supporting evidence only. The agent also checked a worry from a review: the haptics generators are tied to the form's view, so it might keep the view alive. A test with a weak reference proved it does not.
   - Accessibility: `performAccessibilityAudit` UI tests on Log, the form and the Mood & Weather empty state found zero issues. The Mood & Weather screen with data is not audited, because the demo data has no weather.
6. **Screenshots.** Light, dark, large text and form for Log, and light and dark for Mood & Weather, are in [`screenshots/`](screenshots/).
7. **Documentation.** ADR 009 now has the real `makeTabBarController` signature and four tabs. The plan is ticked except the commit steps. [`COMMITS.md`](COMMITS.md) has the suggested commit sequence, the PR text and the messages I must send first.
8. **PR #2 review fixes.** I went through the review with the agent and asked for every finding to be fixed with a failing test first: Mood & Weather now shows an error after a failed read instead of the empty state; the entry form factory takes the dismiss callback, so Today no longer casts what it builds; `SceneDelegate` passes the factory to the tab bar instead of storing it, and the motion manager comment now says honestly that it is one per scene (a shared one would let one iPad window stop tilt for another); Today shows a one-time notice after a corrupt journal is recovered; the jar's 320 pt minimum width is no longer required, so iPad Slide Over does not break the layout; and I restored the Memory Graph column in Alla's leak table.

### How it was checked

- Each task: failing test first, then implementation, a full suite run, and an independent review agent that did not see the implementer's reasoning.
- I read the review findings and the test output; I check the diff myself when I commit.
- Not checked by me yet: how the jar feels on a real iPhone (physics was tuned on the simulator).

### What is left

- I make the commits and the PR, and send the messages to Lena and Vika (ADR 009, 014) and Alla (demo data) first.
- Memory Graph screenshot of the whole app for the slides (Alla's part).
- Slides and the backup demo video, at the end.
- Teammates' parts: History, Insights, Settings, the real shell. Then the Dark Mode / Dynamic Type / VoiceOver pass over the other screens.
