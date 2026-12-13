# Log screen — design

Owner: Olesia (Member 2) · Date: 2026-12-13 · Status: **Approved by Olesia on 2026-12-13** · Branch: `olesia/log-screen` (from `dev` at `f556124`)
Research notes: [`../research/2026-12-13-uikit-dynamics-research.md`](../research/2026-12-13-uikit-dynamics-research.md), [`../research/2026-12-13-notifications-research.md`](../research/2026-12-13-notifications-research.md)
Sources: [roadmap](../../Mood%20Journal%20roadmap.md) · course brief `Final Project.pdf` · lecture notes (`final_project/lecture-guidance.md`, outside the repo) · data-layer ADRs in [`docs/koalla05/adr`](../../koalla05/adr)

## 1. Intent

The Log tab is where a user records how they feel. It is the first screen people see, the main live-demo moment of the presentation, and Member 2's graded contribution. It must:

- let a user log a mood (1–5), tags and an optional note in a few taps;
- make logging feel rewarding: each saved entry becomes a glossy "mood ball" that **drops into a glass jar** holding today's entries (visual direction: Pinterest "mood jar" pin, glossy style);
- reuse the same entry form to **edit** an existing entry, opened from History (Member 3);
- score full marks on the rubric areas it touches: UI per HIG, memory/concurrency, architecture, tests.

## 2. Goals, non-goals, anti-goals

**Goals**

1. Today screen: a glass jar with one ball per entry logged today, a row of 5 mood balls to start logging, and a card showing the latest entry.
2. Entry form (sheet): mood, tags, note, Save. Two modes: new and edit.
3. Animations 1–9 (section 6), all with a Reduce Motion fallback.
4. Dark Mode, Dynamic Type, VoiceOver on every view in this scope.
5. Unit, integration and UI tests; measured per-file coverage of Member 2's files (section 9).

**Non-goals (separate designs later)**

- Settings screen and `NotificationScheduler` (Member 2, next design).
- Mood vs weather screen (Member 2 UI, Member 1 backend).
- Other seasonal themes (winter tree etc.). This design only provides the seam (section 5.4); Member 1 offered to build winter.
- History and Insights screens; changing an entry's date; custom tags.

**Anti-goals (failure even if it "works")**

- UIKit imported in a view model, or business logic in a view controller.
- Retain cycles: any screen or view model that does not deallocate.
- Tests that depend on timing (`sleep`, real clocks, real network, real location).
- Third-party libraries, storyboards or XIBs.
- A UI that breaks with the largest Dynamic Type size or in Dark Mode.
- Logging the user's note text (privacy; lecture "Reverse Engineering", p9).

## 3. Constraints

- UIKit, built in code (lecture 3_1 p14–15: no merge conflicts in a team). iOS 18 deployment target, Xcode 26, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (ADR 006).
- MVVM + Combine, constructor injection, services behind protocols (roadmap; lectures 1_2 p73–75, 1_4 p17). Reference types are `final class` (lecture 1_3).
- Data contract is Member 1's `MoodRepository` (ADR 004): read only through `entriesPublisher` (newest first, main queue, nothing until loaded); `add`/`update` are eager and publish the new list **before** they succeed; repeated `add` with the same id is a no-op success; `.readFailed` means writes are refused and `[]` is not "empty journal".
- Weather through `CurrentWeatherProviding` (ADR 007): call `requestPermissionIfNeeded()` when the screen appears; `currentWeather()` never fails, delivers once on main, ≤5 s.
- Test doubles available: `MockMoodRepository` (with `emitsImmediately: false` + `finishLoading()`), `assertDeallocated`, `Lifecycle.logDeinit`, `MoodJournalUITestCase` (`-resetData`, `-seedDemoData`, `-disableWeather`).
- CI rule: no `assign(to:on: self)`.
- One working day of effort.

## 4. Approaches considered

| | Approach | Trade-off | Verdict |
| --- | --- | --- | --- |
| 1 | One `LogMoodViewModel` for jar and form | Fewest files; one class with two jobs; History would need the jar VM to edit | Rejected: weak separation of concerns |
| **2** | **Two view models (Today + entry form) and a factory closure that builds the form** | A few more small files; each VM has one job and is tested alone; History reuses the form with one call | **Chosen by Olesia** |
| 3 | As 2, plus a Coordinator object for navigation | Most "textbook"; an extra class and weak navigation references for a single form; roadmap marks coordinator optional | Rejected for now; 2 → 3 is a cheap upgrade later |

## 5. Design

### 5.1 Screens and flow

```
Tab "Log" ─► TodayViewController (nav title "Today")
              ├─ JarView            today's balls (physics)
              ├─ MoodPickerView     5 balls: Awful · Bad · Okay · Good · Great
              └─ LatestEntryCard    latest entry today, or empty-state text
     tap a mood ball ─► makeEntryForm(.new(mood)) ─► sheet
     tap latest card  ─► makeEntryForm(.edit(entry)) ─► sheet

EntryFormViewController (sheet, nav bar: Cancel · title · Save)
   mood row (5 small balls, selected one highlighted), tag chips, note
   Save success ─► haptic + dismiss ─► repository publishes ─► Today sees a new id ─► ball drops
```

Decisions (Olesia):
- After saving a **new** entry the user stays on Today; confirmation happens in place (the ball drop + success haptic). No tab switch (HIG: the app does not navigate on its own).
- **Edit** uses the same form in a sheet; Save dismisses it and the user is back where they came from.
- Visual style **A (glossy)**: soft light blue background, white rounded cards, glossy mood balls with drawn faces, glass jar (section 7).

The drop animation is driven by **data, not by the form**: the form only saves; `TodayViewModel` notices a new id in `entriesPublisher` and tells the jar to drop it. So an entry added anywhere (form, later a widget, demo data) behaves the same, and the form knows nothing about the jar.

**Updates are played only while the jar is visible** (builder's call, from the intent in section 1). ADR 004 publishes the new list *before* `add` succeeds, so the insert reaches `TodayViewModel` while the form sheet still covers Today; edits and deletes from History arrive while Today is on another tab. Therefore:

- `TodayViewModel` has `func setJarVisible(_ visible: Bool)`. While not visible it **buffers** diffs and merges them into one pending `JarUpdate` (an id inserted then removed cancels out; inserted then changed stays inserted with the latest mood).
- On `setJarVisible(true)` it emits the merged update once, so the ball drops right after the sheet slides away, and a ball edited in History cross-fades when the user comes back.
- `TodayViewController` calls `setJarVisible(false)` before presenting the form and in `viewWillDisappear`, and `setJarVisible(true)` in the form's dismissal completion and in `viewDidAppear`. Page sheets do not trigger the presenter's appearance callbacks, so the dismissal completion is required. Both swipe-down and Save/Cancel end in the same completion, using `UIAdaptivePresentationControllerDelegate.presentationControllerDidDismiss` for swipe-down.
- `state` (balls, latest, counts) is always up to date. Only the *animation stream* is deferred, so VoiceOver and layout never show stale data.

### 5.2 Components and files

All new code in the app target unless noted. View models import `Foundation` and `Combine` only.

| File | Layer | Responsibility |
| --- | --- | --- |
| `ViewModels/Today/TodayViewModel.swift` | VM | Subscribes to `entriesPublisher` + `loadOutcomePublisher`; filters **today** (injected `Calendar` and `now`); publishes `state` and a stream of jar updates (5.3) |
| `ViewModels/Today/JarDiff.swift` | VM (pure) | `static func make(old:new:) -> JarUpdate` — inserted, removed, changed (mood changed) ids; no side effects |
| `ViewModels/EntryForm/LogMoodViewModel.swift` | VM | Form state and `save()`; name kept from the roadmap |
| `ViewModels/EntryForm/EntryFormMode.swift` | VM | `enum EntryFormMode { case new(MoodLevel?) ; case edit(MoodEntry) }` |
| `Views/Today/TodayViewController.swift` | View | Builds the screen, binds to `TodayViewModel`, presents the form through the factory |
| `Views/Today/JarView.swift` | View | Glass jar drawing + `UIDynamicAnimator`; implements `MoodContainerView` |
| `Views/Today/MoodContainerView.swift` | View | Protocol: the theme seam (5.4) |
| `Views/Today/LatestEntryCardView.swift` | View | Card: ball, mood title, tags, time, weather symbol if present |
| `Views/Components/MoodBallView.swift` | View | Reusable glossy ball with face; sizes S/M/L; used by History/Insights too |
| `Views/Components/MoodPickerView.swift` | View | Row of 5 `MoodBallView` buttons + titles; reports the picked `MoodLevel` |
| `Views/Components/TagChipsView.swift` | View | Wrapping chips for `MoodTag.allCases`, toggle on tap |
| `Views/Components/MoodLevel+Color.swift` | View | Dynamic light/dark `UIColor` per mood (base, highlight, shadow). **Shared with the team** |
| `Views/Components/Theme.swift` | View | Background, card, corner radius, spacing constants; dynamic colors |
| `Views/EntryForm/EntryFormViewController.swift` | View | Form UI, binds to `LogMoodViewModel`, Cancel/Save, discard confirmation |
| `Services/Feedback/HapticsPlaying.swift` | Service | Protocol + `UIKitHaptics` (`success`, `selection`, `lightImpact`) |
| `Services/Feedback/MotionPreferences.swift` | Service | Protocol `isReduceMotionEnabled` + change publisher; system implementation |
| `Services/Feedback/TiltProviding.swift` | Service | Protocol publishing a gravity vector; `CoreMotionTiltProvider` (accelerometer, no permission needed) and `NoTiltProvider` |
| `App/SceneDelegate.swift` (edit) | Composition | Replace the Log placeholder; build `makeEntryForm` and expose it for History |

Haptics, motion preferences and tilt are services behind protocols because a view controller test or UI test must not depend on hardware. They are used by **views** (they are presentation effects), injected through the view controller's `init`.

### 5.3 View model contracts

```swift
// Today
struct TodayState: Equatable {
    enum Phase: Equatable { case loading, ready, readFailed(message: String) }
    var phase: Phase
    var balls: [JarBall]            // today's entries, oldest first (drop order), capped (see below)
    var hiddenCount: Int            // entries beyond the cap, shown as "+N"
    var latest: MoodEntry?          // newest entry today
    var canLog: Bool                // false while loading or after readFailed
}
struct JarBall: Equatable, Identifiable { let id: UUID; let mood: MoodLevel }
struct JarUpdate: Equatable {
    var inserted: [JarBall]; var removed: [UUID]; var changed: [JarBall]
    var isInitial: Bool             // first load: place balls without dropping
}

@MainActor final class TodayViewModel {
    @Published private(set) var state: TodayState
    let jarUpdates: AnyPublisher<JarUpdate, Never>
    init(repository: MoodRepository, calendar: Calendar = .current,
         now: @escaping () -> Date = Date.init,
         dayChanges: AnyPublisher<Void, Never>)   // significantTimeChange in the app, a subject in tests
    func setJarVisible(_ visible: Bool)            // buffers jarUpdates while hidden (5.1)
}

// Entry form
struct EntryFormState: Equatable {
    var mood: MoodLevel?
    var tags: Set<MoodTag>
    var note: String
    var isSaving: Bool
    var errorMessage: String?       // RepositoryError.errorDescription
    var canSave: Bool               // mood != nil && !isSaving && (mode == .new || hasChanges)
    var hasChanges: Bool            // drives the discard confirmation
    var title: String               // "New entry" / "Edit entry"
}

@MainActor final class LogMoodViewModel {
    @Published private(set) var state: EntryFormState
    let didFinish: AnyPublisher<Void, Never>        // saved; the view plays haptics and dismisses
    init(mode: EntryFormMode, repository: MoodRepository,
         weatherProvider: CurrentWeatherProviding, now: @escaping () -> Date = Date.init)
    func selectMood(_ mood: MoodLevel)
    func toggleTag(_ tag: MoodTag)
    func updateNote(_ text: String)                 // trimmed to 500 characters
    func onAppear()                                 // .new mode: weather permission request
    func save()
    func dismissError()
}

typealias EntryFormFactory = (EntryFormMode) -> UIViewController   // lives in the View layer
```

Rules:

- **Save (new):** `isSaving = true` → `weatherProvider.currentWeather()` → `MoodEntry(id: draftID, date: now(), mood, tags, note trimmed, weather)` → `repository.add` → success: `didFinish`; failure: `errorMessage`, `isSaving = false`, inputs kept. `draftID` is created once per form, so a double tap cannot create two entries (ADR 004 rule 6).
- **Save (edit):** no weather fetch; keep `id`, `date`, `weather`; change mood/tags/note → `repository.update`. Same success/failure handling. `notFound` (deleted elsewhere) shows its message.
- **Today filter:** entries with `calendar.isDate(entry.date, inSameDayAs: now())`. Re-evaluated on every repository emission and on `dayChanges`.
- **Cap:** at most 24 balls in the jar (newest 24 of today); the rest counted in `hiddenCount`. `JarDiff` works on the **capped** list, so the 25th entry is an ordinary diff: the oldest ball shrinks away and the new one drops.
- **Bulk changes are re-placed, not animated** (builder's call): the first load, a day change via `dayChanges`, and a change that removes all balls at once (later "delete all data") produce `isInitial = true`. The jar then cross-fades to the new set without physics. Rain or mass-shrinking of 20 balls reads as a glitch, not feedback.
- **Weather permission** (builder's call): `LogMoodViewModel.onAppear()` calls `weatherProvider.requestPermissionIfNeeded()` in `.new` mode only. The form's view controller calls it in `viewDidAppear`. This asks in context (HIG: request access when the feature is about to be used), not on app launch. The system alert is modal, so it is answered before Save can be tapped, and the 5 s weather timeout is not consumed (the concern behind ADR 007). Edit mode never fetches weather, so it never asks.
- **Loading:** before the first emission `phase = .loading`, `canLog = false`, no empty-state text. `.readFailed` → `phase = .readFailed`, `canLog = false`, card shows the error.
- **Subscriptions:** every `sink` uses `[weak self]`; cancellables are stored per object; no `assign(to:on: self)`; no `receive(on:)` after repository publishers (ADR 004 rule 3).

### 5.4 Theme seam (Strategy)

```swift
@MainActor protocol MoodContainerView: UIView {
    func apply(_ update: JarUpdate, reduceMotion: Bool)
    func setTilt(_ gravity: CGVector)     // no-op for containers without physics
}
```

`JarView` is the only implementation in this design. A winter tree (Member 1) would implement the same protocol (e.g. balls hang at fixed slots) and `TodayViewController` would receive a different container — no view-model change. Which container is used is decided in `SceneDelegate`.

### 5.5 Composition

`SceneDelegate` builds, from `AppServices` (Member 1):

```swift
let makeEntryForm: EntryFormFactory = { [weak ...] mode in
    let vm = LogMoodViewModel(mode: mode, repository: services.repository,
                              weatherProvider: services.weatherProvider)
    return UINavigationController(rootViewController: EntryFormViewController(viewModel: vm, haptics: haptics))
}
```

and passes it to `TodayViewController` and (later) to History. Only the Log tab line in `makeTabBarController()` changes; the tab keeps id `nav.log` and title "Log". The factory captures services, not view controllers, so it creates no cycle. Member 4 may later move this into an `AppDependencies` object without touching the screens.

## 6. Animations

All respect `MotionPreferences.isReduceMotionEnabled`: with it on, movement becomes a short cross-fade, tilt and shimmer are off, haptics stay.

| # | Trigger | Effect | Tool |
| --- | --- | --- | --- |
| 1 | New entry saved | Ball appears above the jar, falls, bounces off the jar walls and other balls, settles; success haptic when the form closes; at most one soft impact haptic per drop (throttled) | `UIDynamicAnimator` (gravity, collision with jar `UIBezierPath` boundary, elasticity) |
| 2 | Tap a mood ball (picker or form) | Spring squash-and-grow | `UIView.animate(usingSpringWithDamping:)` on `transform`; light impact haptic |
| 3 | Screen first appears / app launch | Today's balls already resting, no drop | `JarUpdate.isInitial` → place directly |
| 4 | Tap a tag | Chip fills with the mood color; selection haptic | `UIView.animate` |
| 5 | Save enabled/disabled | Button fades between grey and accent | `UIView.animate` |
| 6 | Device tilt | Balls roll slightly toward the low side (only while Today is visible) | `TiltProviding` (CoreMotion `deviceMotion.gravity`, updates on `.main`, ~30 Hz) → gravity direction with a dead-band so the animator can pause; no permission needed; unavailable in the Simulator, so device-only demo |
| 7 | Idle | Highlight on balls slowly shimmers | `CAGradientLayer` + `CABasicAnimation` |
| 8 | Entry's mood edited | Ball cross-fades to the new color and face, no drop | `UIView.transition(.transitionCrossDissolve)` |
| 9 | Entry deleted (History) | Ball shrinks and fades; others settle by physics | `UIView.animate` scale + remove from animator |

Priority: 1–5 first, then 8, 9, 7, 6.

## 7. Visual design

- Background `#EEF3FB` light / `#0F1424` dark; cards white / `#1B2236`, corner radius 24, soft shadow (light only).
- Mood colors (glossy radial gradient light center → saturated edge, white top highlight):
  Awful purple, Bad blue, Okay teal, Good green, Great coral-red. Exact hex values left to the builder; each needs a light and dark variant and ≥3:1 contrast against the card for the ball outline.
- Faces drawn with `CAShapeLayer` (eyes + mouth curve per mood), not emoji, so they scale cleanly.
- Jar: semi-transparent glass body with a grey lid and highlight, drawn with `UIBezierPath`/`CAShapeLayer`. **Collisions use separate line segments** (left wall, a few short segments for the rounded bottom, right wall, open top), not the drawn path: `UICollisionBehavior` treats an open path as closed and does not support concave paths (research note, unverified by Apple docs, so this is prototyped first). Boundaries are rebuilt in `layoutSubviews` when the jar size changes, and balls outside are re-placed with `updateItem(usingCurrentState:)`.
- Balls override `collisionBoundsType` to `.ellipse`; `allowsRotation = false` so the highlight stays on top; new balls spawn above the jar mouth, never intersecting a boundary.
- Colors in layers are `CGColor`s and do not follow Dark Mode by themselves: resolve them in `layoutSubviews` (iOS 18 automatic trait tracking) or via `registerForTraitChanges`.
- Typography: system text styles only (`.largeTitle`, `.headline`, `.body`, `.footnote`) with `adjustsFontForContentSizeCategory`.
- At accessibility text sizes the picker wraps to two rows and the screen scrolls; the jar keeps a minimum height.

## 8. Accessibility and identifiers

- VoiceOver: each mood ball "Awful" … "Great" (button, `.selected` when chosen); jar as one element: "Today, 3 entries: Good, Bad, Great"; latest card "Latest: Good, Work and Sport, 4:17 PM, edit". Tags are toggle buttons.
- Accessibility identifiers (for UI tests, Member 3 and Member 1):
  `today.jar`, `today.mood.1`…`today.mood.5`, `today.latest`, `form.mood.1`…`form.mood.5`, `form.tag.<rawValue>`, `form.note`, `form.save`, `form.cancel`, `form.error`.
- Cancel with changes asks "Discard changes?" (action sheet); swipe-down is blocked while there are changes (`isModalInPresentation`).

## 9. Tests

Lecture 1_4 style: `final class …Tests: XCTestCase`, `sut`, setup in `setUpWithError`, one behaviour per test, descriptive `test…` names, edge cases explicit. No sleeps: the mock repository is synchronous; weather uses a fake provider returning `Just`.

| Kind | Target | Behaviours |
| --- | --- | --- |
| Unit, pure | `JarDiff` | first load is initial; new id → inserted; missing id → removed; mood change → changed; tag-only change → nothing for the jar |
| Unit, VM | `TodayViewModel` | loading until the repository emits; only today's entries; cap and `hiddenCount`; `latest`; day change re-filters; `readFailed` disables logging; insert after initial produces a drop update; while hidden, updates are buffered and merged and emitted once on `setJarVisible(true)`; day change and remove-all produce `isInitial` |
| Unit, VM | `LogMoodViewModel` | Save disabled without mood; new save sends correct fields, `draftID`, weather or nil; double save → one id; failure keeps inputs and shows message; edit preloads, keeps id/date/weather, calls `update`; edit Save disabled until a change; note trimmed to 500; `notFound` message; `isSaving` toggles |
| Unit, view | `TodayViewController`, `EntryFormViewController`, `MoodPickerView` | state renders (selected ball, Save enabled), accessibility labels and identifiers present, Reduce Motion path uses no animator |
| Memory | all VMs and VCs | `assertDeallocated` after use; `Lifecycle.logDeinit` in each; row in `docs/koalla05/LEAK_CHECK.md` |
| Integration | `LogMoodViewModel` + `TodayViewModel` + real `FileMoodRepository` in a temp folder | saving in the form makes Today emit an insert (lecture 1_4 integration example) |
| UI (XCUITest) | app with `-resetData -disableWeather` | log a mood with a tag and note → form closes, jar has 1 ball, latest card shows it; Cancel with changes asks to discard; edit from latest card changes the mood |

**Coverage:** run the scheme with coverage, then `xcrun xccov view --report --files-for-target MoodJournal.app <xcresult>` filtered to the files in 5.2. Targets: view models ≥ 90 %, views ≥ 60 %. Results go into `docs/olesia/COVERAGE.md` with the command used.

## 10. Left to the builder

Exact colors, physics constants (gravity magnitude, elasticity, ball sizes), layout spacing, the face shapes, file grouping inside the folders, test helper names, order of tasks inside the priorities above.

## 11. Open items for the team

- Member 3 (History): open edit with the injected `EntryFormFactory` (`.edit(entry)`), present as a sheet.
- Member 4 (shell): Log tab line in `SceneDelegate` is replaced by this work; `MoodLevel+Color` and `MoodBallView` are available for History/Insights.
- Member 1: winter theme implements `MoodContainerView`.
