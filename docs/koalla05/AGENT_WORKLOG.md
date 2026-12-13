# Agent worklog — Member 1 (Alla, `koalla05`)

This log records every session where an AI agent was used for my part of the project: tools and prompts, what the agent produced, what I decided or did myself, and how the results were checked. Each session has a **Human** and an **Agent** column so the work report can credit each correctly.

Agent: Claude Code (Claude Opus 5.5) running in the VS Code extension.

---

## Session 1 — 2026-12-12 — Planning and architecture decisions

**Goal:** turn the course requirements and the team roadmap into a personal plan for Member 1 (data layer), and record the architecture decisions as ADRs.

**Inputs**

- `Final Project.pdf` (course requirements and grading rubric), attached by me
- [docs/Mood Journal roadmap.md](../Mood%20Journal%20roadmap.md) (team roadmap, written by me before this session)
- The empty `PLAN.md` and `AGENT_WORKLOG.md` templates in this folder

**Prompt (summary):** "I am Member 1. Create a plan for my part in my folder. Keep a session story of what the agent did and what I did. Ask me as many multiple-choice questions as needed about the architecture. Write ADRs that justify the decisions, e.g. why MVVM and not MVP."

### What happened

1. The agent read the repo, the roadmap and the PDF. It found that my folder already existed as `docs/koalla05/` with two templates, and decided to fill those instead of creating a new folder.
2. The agent asked me 11 multiple-choice questions in three rounds, each with a recommended option and the trade-offs. **I made every decision**:

   | Question | My answer |
   | --- | --- |
   | UI pattern | MVVM + Combine |
   | Persistence | JSON file via Codable |
   | Repository concurrency | GCD serial queue + Combine |
   | Repository API | Live publisher + `AnyPublisher<Void, RepositoryError>` per action |
   | Mood/tag types | Enums for both |
   | Entries per day | Multiple |
   | Packaging | Folders in the app target |
   | Minimum iOS | 16 |
   | Corrupt file | Back up and start empty |
   | Demo data | `-seedDemoData` launch argument |
   | Weather stretch | Optional model field only, for now |

3. The agent wrote the plan and five ADRs from those answers.

### Who did what

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Chose the project (with the team) and wrote the team roadmap | Read the requirements, roadmap and repo layout |
| Defined the task and the documentation format | Wrote the architecture questions and the trade-offs of each option |
| Made all 11 architecture decisions listed above | Drafted `PLAN.md`: scope, file responsibilities, milestones, acceptance checks, risks, slide deliverables |
| — | Drafted ADRs 001–005 with alternatives and reasons for rejecting them |
| — | Added details beyond the questions, listed below for my review |

**Details the agent added on its own** (not asked; I should confirm or change them):

- File envelope with `schemaVersion` and atomic writes (ADR 002)
- Write to disk *before* publishing, so a failed write leaves state unchanged (ADR 003)
- `Deferred { Future { } }` instead of a bare `Future` (ADR 004)
- `LoadOutcome` and `RepositoryError.deallocated` types (ADR 004)
- Colors kept out of the model, and the diffable data source keyed by `MoodEntry.ID` (ADR 005)
- `InMemoryMoodRepository` in the app target for day 1 and UI tests, separate from the test-only mock (PLAN)
- Data layer coverage target of ≥ 85% (PLAN)

### Outputs

- [PLAN.md](PLAN.md)
- [adr/001_mvvm_over_mvp_and_mvc.md](adr/001_mvvm_over_mvp_and_mvc.md)
- [adr/002_json_file_persistence.md](adr/002_json_file_persistence.md)
- [adr/003_gcd_serial_queue_and_combine.md](adr/003_gcd_serial_queue_and_combine.md)
- [adr/004_repository_api.md](adr/004_repository_api.md)
- [adr/005_model_and_project_setup.md](adr/005_model_and_project_setup.md)

### Verification

- Documents only; no code was written or run in this session.
- The plan's milestones and file ownership were checked against the roadmap's timeline and team split. The plan does not change other members' scope.
- **Still to do (human):** review the ADRs, share ADR 001 and ADR 004 with the team before kickoff, and confirm the agent's added details above.

---

## Session 2 — 2026-12-12 — Reviewing earlier coursework for reusable ideas

**Goal:** look through my earlier course repositories in `~/SE250` for patterns and lessons that apply to the Mood Journal data layer, and update the plan and ADRs.

**Prompt (summary):** "For reference of what we learnt during the course, look at my local repositories in folder SE250. Maybe there are additional ideas for how to implement something."

### What happened

1. The agent surveyed all six repositories: `P1`, `apd-hw-1`, `assignment2` (HW2), `apd-hw-3`, `app-hw4`, `app-hw5`. It then read in full the ones relevant to us: HW4 Catinder (UIKit MVVM, JSON store, launch environment, UI tests, CI), HW3 StudentDirectory (store, seed data, mutation tests), HW5 (module boundaries) and HW2 (actor concurrency). It also read the Xcode build settings and my HW4 worklog.
2. **Main finding:** the course setup (Xcode 26) makes every type `@MainActor` by default (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`). That conflicts with our background-queue repository from ADR 003, and in HW4 the same setting caused a deallocation crash on Xcode 26.3. The course projects also target iOS 18, while our ADR 005 said iOS 16.
3. The agent asked three questions. **I decided:**

   | Question | My answer |
   | --- | --- |
   | How to handle the Xcode 26 MainActor default | Keep the default, mark the data layer `nonisolated` (as in HW4) |
   | Minimum iOS version | iOS 18, like the course (changed from iOS 16) |
   | Which earlier patterns to adopt | All four: `AppEnvironment` launch flags, relaunch persistence UI test, shared UI test base class, GitHub Actions CI |

4. The agent wrote ADR 006 and updated ADR 003, ADR 005 and the plan.

### Who did what

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Wrote the earlier homework the ideas come from | Read six repositories and their build settings; picked out what is relevant to this project |
| Asked for the review | Found the MainActor isolation conflict and the iOS version mismatch |
| Made the three decisions above | Wrote [ADR 006](adr/006_mainactor_default_and_nonisolated_data_layer.md); revised ADR 005 sections 4–6 and ADR 003 |
| — | Updated [PLAN.md](PLAN.md): new files, milestones, acceptance checks, risks, a "Reused from earlier coursework" table and HW4 lessons for the team |

**Details the agent added on its own** (for my review):

- The `-resetData` flag (HW4's `CATINDER_RESET` idea) and fixed UUIDs in the demo seed (HW3's idea)
- A test that the repository is deallocated, and a test that encodes on a background queue
- The `screen.element` accessibility-ID convention and HW4's XCUITest pitfalls to share at kickoff
- `RepositoryError: LocalizedError`, keeping error messages out of view controllers

### Outputs

- New: [adr/006_mainactor_default_and_nonisolated_data_layer.md](adr/006_mainactor_default_and_nonisolated_data_layer.md)
- Changed: [adr/005_model_and_project_setup.md](adr/005_model_and_project_setup.md) (iOS 18, `AppEnvironment`, HW5 reference), [adr/003_gcd_serial_queue_and_combine.md](adr/003_gcd_serial_queue_and_combine.md) (link to ADR 006), [PLAN.md](PLAN.md)

### Verification

- Documents only; no code was written or run, and the earlier repositories were only read, not changed.
- The build settings in this entry (`SWIFT_DEFAULT_ACTOR_ISOLATION`, `IPHONEOS_DEPLOYMENT_TARGET = 18.0`, `SWIFT_VERSION = 5.0`) were read directly from the HW3 and HW4 `project.pbxproj` files. The deallocation crash comes from the comment in HW4's `FavoritesStore.swift`.
- **Still to do (human):** when the team creates the Xcode project, confirm it has the same isolation and iOS 18 settings.

---

## Session 3 — 2026-12-12 — Plan format: ordered milestones instead of a timetable

**Prompt (summary):** "I don't want the plan to have a When column with explicit days. Just ordering 1, 2, 3, 4 is enough."

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Decided the plan should show order, not times | Replaced the milestones table in [PLAN.md](PLAN.md) with a numbered list of 10 steps, each with its "Done when" check |
| — | Reworded four other mentions of "day 1/day 2" in the plan so nothing depends on the timetable. Not asked; for review. |

**Verification:** a search of `PLAN.md` finds no "day 1", "day 2" or clock times. The ADRs and the team roadmap were not changed.

---

## Session 4 — 2026-12-12 — Independent review of the plan and ADRs

**Prompt (summary):** "Run an independent test on the plan and ADRs to see whether we missed anything."

### What happened

1. **The review.** The agent started a separate reviewer agent with no access to this conversation, so it could not just agree with earlier reasoning. The reviewer got the course requirements and rubric, the toolchain facts, the roadmap, the plan, the six ADRs and this worklog. It was asked to check:
   - coverage of the requirements and rubric;
   - contradictions between documents;
   - Swift, Combine, GCD and isolation correctness;
   - testability, missing risks, and anything too big for the scope.

   It returned 13 findings.
2. **Checking the findings.** The main agent checked the ones it could against files:
   - The plan contradicted itself: UI tests were said to use the in-memory repository, but the relaunch test needs the file one.
   - HW4's test targets do not set the default MainActor isolation; only the app target does.
3. **Most serious findings:**
   - Saving before `load()` finished would rewrite the file from an empty list and lose all entries.
   - `.iso8601` date encoding drops fractions of a second, which would break the round-trip and reload tests.
4. **Decisions.** The agent asked four questions. **I decided:**

   | Question | My answer |
   | --- | --- |
   | How to stop a save from running before the load | The repository reads the file in `init`; the public `load()` is removed |
   | Lazy (`Deferred`) or eager actions | Eager: the work starts when the method is called |
   | Mock vs in-memory repository | Keep `InMemoryMoodRepository` in the app with the same timing as the file version, plus a test-only `MockMoodRepository` |
   | What the work report contains | Evidence only (areas, PRs, commits, tests), with no percentages |

### Who did what

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Asked for an independent review | Wrote the reviewer's brief and ran the reviewer agent |
| Made the four decisions above | Checked findings against the files; turned the open questions into choices |
| — | Rewrote [ADR 004](adr/004_repository_api.md); revised ADRs 001, 002, 003, 005 and 006 and [PLAN.md](PLAN.md) |

**Fixes the agent applied without asking** (clear-cut corrections, for my review):

- **ADR 002 (storage):**
  - default date encoding instead of `.iso8601`;
  - create the folder before the first write;
  - back up only a file that fails to decode; for an unreadable file, keep it and refuse writes (`.readFailed`).
- **ADR 003 and 004 (repository):**
  - the list updates before the success value, with one `receive(on: main)` per path;
  - `entriesPublisher` emits nothing until the load finishes;
  - removed `RepositoryError.deallocated`, because the repository lives as long as the app.
- **ADR 006 (isolation):** the full list of `nonisolated` types, including extensions; the protocol marked `@MainActor`; test classes marked `@MainActor`; the HW4 evidence described more carefully.
- **ADR 001 (MVVM):** banned `assign(to:on: self)`; added a deallocation unit test per view model; noted that tab roots never deinit.
- **ADR 005 (setup):**
  - seed and reset written to the file before the repository is created;
  - every UI test uses the file repository;
  - an injected `Calendar` for "per day" logic.
- **Statuses:** ADRs 001 and 004 changed to "Proposed" until the team ratifies them at kickoff.
- **Plan:**
  - CI reports coverage, and the 50% gate applies to the total;
  - the write-failure test no longer depends on file permissions;
  - new tests for every point above;
  - the 85% data-layer target is now a goal, not a gate.

**Not applied:** the reviewer's suggestion to use a single fixed backup file name. A timestamped name costs nothing and keeps older backups.

### Verification

- Documents only; no code was written or run.
- A search shows no remaining references to `Deferred`, `.deallocated`, a public `load()` or a day-based schedule outside the "alternatives considered" sections.
- Swift claims the reviewer marked LIKELY rather than VERIFIED will be confirmed by compiling, once the Xcode project exists:
  - a separate `extension` of a `nonisolated` type is still `@MainActor`;
  - protocols get the default MainActor isolation.

---

## Session 5 — 2026-12-12 — Branching workflow and first commit

**Prompt (summary):** "Create a `dev` branch that we change only through PRs. From `dev`, create a branch for my whole Member 1 part and commit the docs. We will open only one PR at the end."

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Chose the workflow: `dev` changes only through PRs; one long-lived branch per member; one PR at the end | Created `dev` from `origin/main` and pushed it |
| — | Created `member1/data-layer` from `dev` and committed `docs/koalla05/` (plan, ADRs, worklog) |
| — | Turned on GitHub branch protection for `dev`: changes only through a PR with one approval, as in the roadmap's review rule (see verification below) |

**Verification:** `git log` shows the commit on `member1/data-layer`, branched from `dev`; the branch protection result was checked with `gh api`.

---

## Session 6 — 2026-12-12 — Implementing milestones 1–5

**Prompt (summary):** "Now you may start implementing the plan step by step."

### What happened

1. **The blocker.** `dev` had no Xcode project, and the roadmap gives creating it to Member 4. The agent asked how to proceed. **I decided:** Member 1 creates the project shell now, so the team is not blocked; Member 4 builds the real tab bar on top of it.
2. **The project shell.** The agent based it on my HW4 project, which already has the course's Xcode 26 settings:
   - iOS 18, default MainActor isolation, Swift 5 mode;
   - **folder-synchronized groups**, so adding a file never changes `project.pbxproj` (this removes the roadmap's main merge-conflict risk);
   - a shared scheme with code coverage on;
   - a placeholder three-tab shell.
3. **Milestones 1–5,** one commit each, every step built and tested on the iPhone 17 simulator (Xcode 26.6):

   | Milestone | What was built | Tests |
   | --- | --- | --- |
   | 1 Shared tooling | `MoodJournalUITestCase` (from HW4), app-shell smoke UI test, GitHub Actions workflow with coverage summary | 1 UI test |
   | 2 Kickoff foundation | `MoodEntry`, `MoodLevel`, `MoodTag`, `WeatherSnapshot`, `MoodRepository` protocol, `InMemoryMoodRepository`, test-only `MockMoodRepository` | 19 unit tests |
   | 3–4 File repository | `FileMoodRepository`, `StoredEntries` | 22 unit tests |
   | 5 Demo data and flags | `DemoDataSeeder` (SplitMix64, fixed ids, 7-day streak, tag-to-mood patterns), `AppEnvironment`, wired into `SceneDelegate` | 16 unit tests |

4. **Bugs that tests found during implementation:**
   - **A real concurrency bug.** With the first design (send on the background queue, then `receive(on: .main)`), a test received the same list **twice**. A `CurrentValueSubject` can do that when a send races with a subscription on another thread. Fix: the subjects are touched only on the main queue, and one main-queue block publishes the list and then completes the action. ADRs 003 and 004 are updated to match.
   - **A wrong test fixture date** (the "2026-12-01" timestamp was really 2026-11-28). Fixed in the test helper.
   - **A missing `import Combine`**, required by the member-import-visibility setting.
5. **One extra the agent added:** a file written by a newer schema version is treated like an unreadable file (kept, writes refused), so older code never overwrites newer data.

### Who did what

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Decided that Member 1 creates the project shell | Built the project from the HW4 template; wrote all code and tests in this session |
| Plan, ADRs and all design decisions (sessions 1–4) that the code follows | Found and fixed the double-delivery race; updated ADRs 003/004 and ticked the plan's checks |

### Verification (evidence)

- Full suite: **58 tests passed, 0 failed** (unit and UI), from the `.xcresult` summary.
- Coverage of the app target: **95.3%** (`xcrun xccov view --report`). The placeholder screen is covered by the UI smoke test.
- Flakiness: repository tests repeated 20 times, and all unit tests repeated 50 times after the race fix, with no failures.
- No build warnings. `grep` finds no `import UIKit` in `Model/` or `Services/`. The reviewer's "likely" claim that `nonisolated extension` is valid is now confirmed by the compiler.
- **Not yet verified:** the GitHub Actions run, since the branch is not pushed. Milestones 6–10 need the other members' screens.

---

## Session 7 — 2026-12-12 — Weather stretch goal and slide notes

**Prompt (summary):** "No need for an early PR. Can we continue working on the milestones?"

### What happened

1. **Choosing the work.** Milestones 6, 7 and 9 need the other members' screens. The agent offered the remaining Member 1 work and asked the weather design questions. **I decided:**

   | Question | My answer |
   | --- | --- |
   | What to do now | The weather stretch goal and slide notes for my part |
   | Where the weather is for | Device location (CoreLocation) |
   | Who attaches weather to an entry | The Log view model asks a service when saving; the repository stays a pure store |

   I also decided against an early PR. All work stays on `member1/data-layer` (later renamed `alla/data-layer`, session 9) until the single final PR.
2. **Checking the API first.** Before designing, the agent made one live Open-Meteo request (central Kyiv's public coordinates, nothing personal). It confirmed the response shape and the HTTP 400 error format. A copy of that real response is used as a test fixture.
3. **The design** is recorded in [ADR 007](adr/007_weather_stretch_goal.md). Then the code:
   - `CoreLocationProvider`: permission flow, one reading, concurrent requests share it;
   - `OpenMeteoWeatherService`: `dataTaskPublisher`, WMO code mapping;
   - `CurrentWeatherProvider`: 5 s timeout, never fails;
   - `NoWeatherProvider` and the `-disableWeather` flag, which UI tests always pass;
   - the location permission text.
4. **Slide notes** in [SLIDES.md](SLIDES.md): the layer diagram, the double-delivery race as the concurrency story, a test table and a backup slide. The test counts in the notes were checked against the code, and one wrong count (22 → 21) was corrected.

### Who did what

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Chose the scope, the location source and where weather is attached; no early PR | Checked the real API, wrote ADR 007, the weather code, 24 tests and the slide notes |

**Details the agent added on its own** (for my review):

- Coordinates rounded to about 1 km before they leave the device, and never stored
- The `-disableWeather` flag, so UI tests never see a location prompt
- Reduced location accuracy (`kCLLocationAccuracyKilometer`)

### Verification

- **82 tests pass, 0 fail.** App coverage is **96.0%**; `LocationProvider.swift` is at 82%, because the bridge from the real `CLLocationManager` can't be driven by a unit test.
- Unit tests repeated 30 times with no failures. No build warnings.
- The tests make no real network calls: all go through a stub `URLProtocol`.

---

## Session 8 — 2026-12-12 — Preparing the leak check (milestone 9)

**Prompt (summary):** "Okay, prepare milestone 9 now." (Earlier in the session: "So for now we can't build anything else; we should wait for my teammates?" The agent confirmed that milestones 6, 7 and 9 need the teammates' screens, and listed what does not: pushing the branch, a teammate start guide, leak-check preparation, a work-report template.)

### Who did what

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Chose to prepare milestone 9 now | Wrote the toolkit below, its tests and the checklist |

**Built:**

- **`assertDeallocated`** (test helper): creates an object, uses it, drops every reference, waits up to 1 s for main-queue work, and fails with a hint if the object is still alive. A test proves it in both directions: it passes for a `[weak self]` sink and **catches a real Combine retain cycle** (an expected failure via `XCTExpectFailure`).
- **Deallocation tests** for `FileMoodRepository`, `InMemoryMoodRepository`, `CurrentWeatherProvider` and a view controller (the pattern for Members 2–4). They replace the earlier one-off repository deallocation test.
- **`Lifecycle.logDeinit(self)`**: debug-only `os.Logger` lines, added to every class so far. It replaces the plain `print` in `FileMoodRepository`.
- **`scripts/check-memory-rules.sh`**, run in CI before the tests: fails on `assign(to:on: self)`. Checked against a planted bad file (exit 1, with file and line) and our real code (exit 0). The correct forms `assign(to: &$x)` and `on: label` pass.
- **[LEAK_CHECK.md](LEAK_CHECK.md)**: the rules, five steps (deinit log, unit test, console check, Memory Graph with a screenshot, optional Instruments) and a results table per screen and owner.

**Agent's choice, for my review:** the `assertDeallocated` closure style over a "track in tearDown" helper. XCTest runs teardown blocks while `setUp` properties still hold the object, which would cause false alarms.

**Agent's mistake, corrected:** the plan and worklog update failed on an ambiguous search text, but the code commit went through without them. The docs were added in a follow-up commit.

### Verification

- **87 tests: 86 passed and 1 expected failure** (the helper catching the planted cycle), 0 unexpected failures. App coverage is 95.7%. No build warnings.
- **Still to do (team):** the results table rows for Members 2–4, the Memory Graph run and the screenshot, once their screens exist.

---

## Session 9 — 2026-12-12 — Independent code review before the PR

**Prompt (summary):** "Okay great, now run an independent check. If everything is good we will open the PR to dev after my approval."

### Who did what

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Asked for an independent check before the single PR | Ran a separate reviewer agent over the whole branch: **no blockers, 10 findings** |
| Decided 4 questions (below) | Applied the fixes, wrote tests for each, updated ADRs 002 and 004–007, the plan and the slide notes |
| Renamed the branch to `alla/data-layer` and pushed it (the agent did not push) | Updated the docs to the new branch name from this session on |
| Will approve or reject opening the PR into `dev` | Did **not** open the PR; waiting for approval |

**Alla's decisions:**

1. **Same id added twice:** ignore it and succeed (ADR 004, rule 6).
2. **Several windows:** both fixes, one shared store (`AppServices`) and one window only (`Config/MoodJournal-Info.plist`) (ADR 005 §7).
3. **Location permission:** asked when the Log screen opens, through `requestPermissionIfNeeded()` (ADR 007, decision 3).
4. **CI:** runs only on PRs and manually.

**Added by the agent without asking, for review:**

- The file's `schemaVersion` is read before the entries. A file from a newer app is kept and writes are refused, instead of being moved aside as corrupt.
- A random suffix when a corrupt-file backup name is already taken.
- `.completeFileProtection` on the journal file.
- Demo seed: just after midnight, today's entry could land in the future; it is now clamped to today.
- `MockMoodRepository.echoesWrites`, for view models that react to the list.
- CI: `OS=latest` for the simulator, and the `.xcresult` is uploaded when a run fails.
- Doc fixes: the read-failure state emits `[]`, so screens must check `loadOutcomePublisher`.

**Found while verifying:** a flaky test stub. `StubWeatherService` used `receive(on: .global())`, and on a concurrent queue Combine can deliver the completion before the value. It now uses a private serial queue. One run also failed with "Mach error -308 server died", a simulator crash, not a test failure.

**Not fixed (known):**

- No `Assets.xcassets`, so no app icon. Left for Member 4 (UI).
- Unit tests run inside the app, so the app's scene reads the simulator's real store during unit runs. It only reads, so it was left as is.

### Verification

- **98 tests: 97 passed and 1 expected failure**, 0 unexpected failures. App coverage is 96.6%. No build warnings.
- After the stub fix, all unit tests repeated 150 times (5 runs × 30 iterations) with no failures.
- The built `Info.plist` has `UIApplicationSupportsMultipleScenes = false` and still has the location usage text.
- Alla approved the PR text (her edits: written as "I", parts named instead of member numbers, a table of what is waiting on other parts). The agent pushed and opened PR #1 into `dev`.
- **The first CI run (Xcode 26.3) failed:** the test host crashed three times with "pointer being freed was not allocated". Alla noticed the failure. All three crashing tests released a `NoWeatherProvider`, the case ADR 006 warned about. The agent marked it `nonisolated` (the HW4 fix). Xcode 26.3 is not installed locally, so the fix is confirmed by CI only.

---

## Session 10 — 2026-12-13 — Fixing the PR #1 review comments

**Goal:** answer the two review comments from Olesia on PR #1 (the PR was already approved).
**Prompt (summary):** "Look at the comments on my PR and let's fix them if they are valid."

### Who did what

| Human (Alla) | Agent (Claude Code) |
| --- | --- |
| Asked to check the review comments and fix the valid ones | Read both comments and the code; found both valid |
| Chose to switch the file protection level (comment 1) | Switched to `.completeFileProtectionUntilFirstUserAuthentication`, explained why in the code and ADR 002 |
| Chose the reviewer's `emitsImmediately` flag for the mock (comment 2) | Added `emitsImmediately: Bool = true` and `finishLoading()` to `MockMoodRepository`, 2 tests, updated ADR 004 |

**Comment 1, file protection (valid).** `.completeFileProtection` locks the file whenever the screen is locked. A save just before locking, or a background action later (reminder), would fail with `.writeFailed`. The agent also pointed out that a read at a background launch would fail and make the repository refuse all writes until the next launch. Now the file is encrypted until the first unlock after a reboot, Apple's default for app data.

**Comment 2, mock loading state (valid).** The mock published entries in `init`, while `FileMoodRepository` publishes nothing until the file is read. With `emitsImmediately: false` the mock now behaves like the real repository: both publishers stay silent until `finishLoading()`, which sends the load outcome and then the entries, in the real repository's order.

**Added by the agent without asking, for review:**

- `finishLoading()` does nothing the second time.
- With `echoesWrites = true`, a write made while the mock is still loading first finishes loading, because the real repository runs writes only after its file is read.

### Verification

- Unit tests (iPhone 17 simulator): **99 executed, 0 unexpected failures** (1 expected failure, the leak-check self-test).

---

<!-- Template for the next sessions:

## Session N — YYYY-MM-DD — <topic>

**Goal:**
**Prompt (summary):**

### Who did what
| Human (Alla) | Agent (Claude Code) |
| --- | --- |

### Outputs
### Verification (tests run, coverage, screenshots, manual checks)
-->
