# Log Screen Implementation Plan — Member 2 (Olesia)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. Tick a task's boxes in the same commit that completes it.

**Goal:** Build the Log tab: a Today screen with a glass jar of glossy mood balls (UIKit Dynamics) and a reusable entry form for new and edited entries, with animations, accessibility and tests.

**Architecture:** MVVM + Combine. `TodayViewModel` turns repository data into today's jar state plus a deferred stream of jar updates. `LogMoodViewModel` owns the form. Each view model publishes one `State` struct. Views are UIKit in code. Presentation effects (haptics, Reduce Motion, tilt) sit behind protocols. The form is built by an injected `EntryFormFactory`.

**Tech Stack:** Swift 5 mode, Xcode 26, iOS 18 deployment target, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, UIKit, Combine, UIKit Dynamics, Core Animation, CoreMotion, XCTest, XCUITest. No third-party libraries.

**Spec:** [`specs/2026-12-13-log-screen-design.md`](specs/2026-12-13-log-screen-design.md) · ADRs: [`adr/`](adr/README.md) · Research: [`research/`](research/) · Team data contract: [`../koalla05/adr/004_repository_api.md`](../koalla05/adr/004_repository_api.md)

## Global Constraints

- Only files under `Views/`, `App/` and `Services/Feedback/` import UIKit. `ViewModels/` imports `Foundation` and `Combine` only.
- Every class is `final`. Every `sink` uses `[weak self]`. Cancellables are stored on the owning object. `assign(to:on: self)` is banned (CI script `scripts/check-memory-rules.sh`).
- No `receive(on:)` after `MoodRepository` publishers (team ADR 004 rule 3).
- Every view controller, view model and container view has `deinit { Lifecycle.logDeinit(self) }` and an `assertDeallocated` test.
- UI is built in code: no storyboards or XIBs, and system text styles with `adjustsFontForContentSizeCategory = true`.
- Tests follow lecture 1_4 style: `final class …Tests: XCTestCase`, a `sut` property, setup in `setUpWithError`, one behaviour per test with a descriptive `test…` name. No `sleep`, real clock, real network or real location. Use `Fixtures.referenceDate`.
- Values fixed by the spec:
  - jar cap: **24** balls;
  - note limit: **500** characters, trimmed;
  - corner radius: **24**;
  - background: `#EEF3FB` light / `#0F1424` dark;
  - card: white / `#1B2236`;
  - Awful purple, Bad blue, Okay teal, Good green, Great coral-red.
- Accessibility identifiers (exact): `today.jar`, `today.mood.1`…`today.mood.5`, `today.latest`, `form.mood.1`…`form.mood.5`, `form.tag.<rawValue>`, `form.note`, `form.save`, `form.cancel`, `form.error`. The tab keeps `nav.log`.
- The project uses file-system-synchronized groups: new files under `MoodJournal/`, `MoodJournalTests/` and `MoodJournalUITests/` join their targets automatically.
- Test command, used by every task. Use `-only-testing:MoodJournalTests/<Class>` for one class, or drop it to run everything:
  `xcodebuild test -project MoodJournal.xcodeproj -scheme MoodJournal -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -parallel-testing-enabled NO -quiet -only-testing:MoodJournalTests/<Class>`
- After each task, run the full unit suite (`-only-testing:MoodJournalTests`) and `sh scripts/check-memory-rules.sh`. Both must pass before committing.

## Review Focus

1. **An entry near midnight:** an entry at 23:59 yesterday is not in today's jar, and one at 00:01 today is. Owned by Task 3.
2. **A note made only of spaces, or longer than 500 characters with emoji:** the note is saved trimmed, and capped at 500 characters without splitting an emoji. Owned by Task 4.
3. **Save tapped twice while the weather fetch is still pending:** exactly one `add` happens. Owned by Task 4.
4. **A mood tapped before the journal has loaded, or after `.readFailed`:** the picker is disabled and the form cannot open. Owned by Tasks 3 and 9.
5. **An entry edited in History after it was deleted elsewhere:** `update` fails with `notFound`, the message shows, and the form stays open. Owned by Task 4.

---

## File Structure

| File | Task |
| --- | --- |
| `MoodJournal/Views/Components/Theme.swift`, `MoodLevel+Color.swift`, `MoodBallView.swift` | 1 |
| `MoodJournal/ViewModels/Today/JarModels.swift` (`JarBall`, `JarUpdate`), `JarDiff.swift` | 2 |
| `MoodJournal/ViewModels/Today/TodayViewModel.swift` (`TodayState`) | 3 |
| `MoodJournal/ViewModels/EntryForm/EntryFormMode.swift`, `LogMoodViewModel.swift` (`EntryFormState`) | 4 |
| `MoodJournal/Services/Feedback/HapticsPlaying.swift`, `MotionPreferences.swift`, `TiltProviding.swift` | 5 |
| `MoodJournal/Views/Today/MoodContainerView.swift`, `JarGeometry.swift`, `JarView.swift` | 6 |
| `MoodJournal/Views/Components/MoodPickerView.swift`, `TagChipsView.swift`, `MoodJournal/Views/Today/LatestEntryCardView.swift` | 7 |
| `MoodJournal/Views/EntryForm/EntryFormViewController.swift`, `EntryFormFactory.swift` | 8 |
| `MoodJournal/Views/Today/TodayViewController.swift` | 9 |
| `MoodJournal/App/SceneDelegate.swift` (modify) | 10 |
| Tests: `MoodJournalTests/<Type>Tests.swift` per task; `MoodJournalTests/Fakes/FeedbackFakes.swift`, `FakeWeatherProvider.swift`; `MoodJournalUITests/LogMoodUITests.swift` | each task |

---

### Task 0: Commit the design record

**Files:**
- Add: `docs/olesia/specs/`, `docs/olesia/adr/`, `docs/olesia/research/`, `docs/olesia/PLAN.md`, `docs/olesia/AGENT_WORKLOG.md`, `docs/WORK_DISTRIBUTION.md`

- [x] **Step 1:** Check that every link in the ADR README and the spec header resolves: `ls` each linked path.
- [ ] **Step 2:** Commit. (docs written; Olesia commits)
```bash
git add docs/olesia docs/WORK_DISTRIBUTION.md
git commit -m "docs: Log screen design, ADRs 001-009, research and plan (Member 2)"
```

### Task 1: Visual foundation — theme, mood colors, glossy ball

**Files:**
- Create: `MoodJournal/Views/Components/Theme.swift`, `MoodLevel+Color.swift`, `MoodBallView.swift`
- Test: `MoodJournalTests/MoodBallViewTests.swift`

**Interfaces:**
- Produces:
  - `enum Theme { static let background, card, secondaryText: UIColor; static let cornerRadius: CGFloat = 24; static let spacing: CGFloat = 16 }`. Colors are dynamic `UIColor { traits in … }` built from the spec values.
  - `extension MoodLevel { var baseColor: UIColor; var highlightColor: UIColor }`. Both are dynamic, with a light and a dark variant.
  - `final class MoodBallView: UIView` with:
    - `init(mood: MoodLevel, size: MoodBallView.Size)` where `enum Size { case small /*28*/, medium /*44*/, large /*96*/ }`;
    - `var mood: MoodLevel { didSet }`;
    - `override var collisionBoundsType: UIDynamicItemCollisionBoundsType { .ellipse }`;
    - `func setShimmering(_ on: Bool)`.
  - Drawing: a radial `CAGradientLayer` (start `(0.35, 0.3)`, end `(1.1, 1.1)`), a white highlight layer, and the face drawn with `CAShapeLayer` per mood. Colors are resolved in `layoutSubviews`, so Dark Mode works through automatic trait tracking (research item 11).
  - Accessibility: `isAccessibilityElement = true`, `accessibilityLabel = mood.title`.

- [x] **Step 1: Write the failing tests** in `MoodBallViewTests`:
  - `testEveryMoodHasDifferentLightAndDarkBaseColor`: for each `MoodLevel.allCases`, the `baseColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))` color differs from the `.dark` one;
  - `testFiveMoodColorsAreDistinct`: the 5 light base colors are pairwise different;
  - `testAccessibilityLabelIsMoodTitle`: `MoodBallView(mood: .great, size: .medium).accessibilityLabel == "Great"`;
  - `testChangingMoodUpdatesLabel`;
  - `testCollisionBoundsAreEllipse`;
  - `testBallIsDeallocated`: `assertDeallocated({ MoodBallView(mood: .okay, size: .large) }) { $0.layoutIfNeeded() }`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/MoodBallViewTests`. Expected: build FAIL (types missing).
- [x] **Step 3:** Implement the three files with the interfaces above. Use exact hex values of your choice for the moods, with ≥ 3:1 contrast of the base color against the card in both appearances.
- [x] **Step 4:** Run the same tests. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): theme, mood colors and glossy MoodBallView`. (Olesia commits)

### Task 2: Jar models, diff and merge (pure)

**Files:**
- Create: `MoodJournal/ViewModels/Today/JarModels.swift`, `JarDiff.swift`
- Test: `MoodJournalTests/JarDiffTests.swift`

**Interfaces:**
- Produces:
```swift
struct JarBall: Equatable, Identifiable { let id: UUID; let mood: MoodLevel }
struct JarUpdate: Equatable {
    var inserted: [JarBall]; var removed: [UUID]; var changed: [JarBall]; var isInitial: Bool
    static let none: JarUpdate          // all empty, isInitial false
    var isEmpty: Bool                    // no inserted/removed/changed and not initial
    func merged(with next: JarUpdate) -> JarUpdate
}
enum JarDiff { static func make(old: [JarBall]?, new: [JarBall]) -> JarUpdate }
```
- Rules:
  - `old == nil` → `isInitial = true`.
  - Non-empty `old` and empty `new` → `isInitial = true` (remove-all is re-placed, ADR 005).
  - `changed` = same id with a different mood.
  - `merged`: insert then remove → nothing; insert then change → insert with the new mood; change then remove → remove; any side `isInitial` → initial.

- [x] **Step 1: Write the failing tests:**
  - `testFirstLoadIsInitial`;
  - `testNewIdIsInserted`;
  - `testMissingIdIsRemoved`;
  - `testMoodChangeIsChanged`;
  - `testSameBallsGiveEmptyUpdate`;
  - `testRemovingAllBallsIsInitial`;
  - `testMergeInsertThenRemoveCancelsOut`;
  - `testMergeInsertThenChangeStaysInsertWithLatestMood`;
  - `testMergeChangeThenRemoveIsRemove`;
  - `testMergeWithInitialIsInitial`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/JarDiffTests`. Expected: FAIL.
- [x] **Step 3:** Implement. Order of `inserted` = order in `new`, oldest first.
- [x] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): JarDiff and JarUpdate merge rules`. (Olesia commits)

### Task 3: TodayViewModel

**Files:**
- Create: `MoodJournal/ViewModels/Today/TodayViewModel.swift`
- Test: `MoodJournalTests/TodayViewModelTests.swift`

**Interfaces:**
- Consumes: `MoodRepository` (team), `JarDiff`, `JarUpdate`, `JarBall` (Task 2).
- Produces:
```swift
struct TodayState: Equatable {
    enum Phase: Equatable { case loading, ready, readFailed(message: String) }
    var phase: Phase; var balls: [JarBall]; var hiddenCount: Int; var latest: MoodEntry?; var canLog: Bool
}
final class TodayViewModel {
    @Published private(set) var state: TodayState
    let jarUpdates: AnyPublisher<JarUpdate, Never>
    init(repository: MoodRepository, calendar: Calendar = .current,
         now: @escaping () -> Date = Date.init, dayChanges: AnyPublisher<Void, Never>)
    func setJarVisible(_ visible: Bool)
}
```
- Rules:
  - Initial state: `phase = .loading`, `canLog = false`.
  - `balls` holds today's entries, oldest first, capped at the newest 24; the rest go to `hiddenCount`.
  - `latest` is the newest of today.
  - A `.readFailed(msg)` load outcome gives `phase = .readFailed(message: RepositoryError.readFailed(msg).errorDescription!)` and `canLog = false`.
  - A `dayChanges` emission recomputes and sends `isInitial`.
  - Starts with the jar **not visible**: updates are buffered with `merged(with:)` and emitted once on `setJarVisible(true)`. While visible, non-empty updates are emitted immediately.

- [x] **Step 1: Write the failing tests.** Use `MockMoodRepository`, a `PassthroughSubject<Void, Never>` for day changes, `now = { Fixtures.referenceDate }`, and a `Calendar` with UTC.
  - `testStartsLoadingAndCannotLog` (`emitsImmediately: false`);
  - `testReadyAfterRepositoryEmits`;
  - `testOnlyTodaysEntriesBecomeBalls`: entries at `daysAgo: 0` and `1`;
  - `testEntryAtMidnightBoundary`: 23:59 yesterday is excluded, 00:01 today is included (Review Focus 1);
  - `testBallsAreOldestFirst`;
  - `testCapKeepsNewest24AndCountsHidden`: 30 entries → 24 balls, `hiddenCount == 6`;
  - `testLatestIsNewestToday`;
  - `testReadFailedDisablesLogging` (Review Focus 4);
  - `testFirstVisibleEmitsInitialUpdate`;
  - `testInsertWhileVisibleEmitsDrop`: `echoesWrites = true`, `repository.add(...)` → `inserted.count == 1`, `isInitial == false`;
  - `testUpdatesAreBufferedWhileHiddenAndMergedOnVisible`: hide, add A, add B, then `setJarVisible(true)` → exactly one emission with 2 inserted;
  - `testInsertThenDeleteWhileHiddenEmitsNothing`;
  - `testDayChangeEmitsInitial`;
  - `testViewModelIsDeallocated`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/TodayViewModelTests`. Expected: FAIL.
- [x] **Step 3:** Implement. Combine `entriesPublisher` with the latest `loadOutcomePublisher` value. Keep `lastBalls: [JarBall]?` and `pending: JarUpdate`. `jarUpdates` is backed by a `PassthroughSubject`.
- [x] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): TodayViewModel with today filter, cap and deferred jar updates`. (Olesia commits)

### Task 4: LogMoodViewModel (entry form)

**Files:**
- Create: `MoodJournal/ViewModels/EntryForm/EntryFormMode.swift`, `LogMoodViewModel.swift`
- Create (tests): `MoodJournalTests/Fakes/FakeWeatherProvider.swift`
- Test: `MoodJournalTests/LogMoodViewModelTests.swift`

**Interfaces:**
- Consumes: `MoodRepository`, `CurrentWeatherProviding` (team).
- Produces:
```swift
enum EntryFormMode: Equatable { case new(MoodLevel?); case edit(MoodEntry) }
struct EntryFormState: Equatable {
    var mood: MoodLevel?; var tags: Set<MoodTag>; var note: String
    var isSaving: Bool; var errorMessage: String?; var canSave: Bool; var hasChanges: Bool; var title: String
}
final class LogMoodViewModel {
    @Published private(set) var state: EntryFormState
    let didFinish: AnyPublisher<Void, Never>
    init(mode: EntryFormMode, repository: MoodRepository,
         weatherProvider: CurrentWeatherProviding, now: @escaping () -> Date = Date.init)
    func onAppear(); func selectMood(_: MoodLevel); func toggleTag(_: MoodTag)
    func updateNote(_: String); func save(); func dismissError()
}
```
- `FakeWeatherProvider: CurrentWeatherProviding`:
  - `requestCount: Int`, `fetchCount: Int`;
  - `var result: WeatherSnapshot?`;
  - `var pending: PassthroughSubject<WeatherSnapshot?, Never>?` — when set, `currentWeather()` returns it, so tests control timing.
- Rules:
  - Titles are `"New entry"` and `"Edit entry"`.
  - `canSave = mood != nil && !isSaving && (mode is .new || hasChanges)`.
  - Note: `updateNote` stores at most 500 `Character`s; `save` stores `note.trimmingCharacters(in: .whitespacesAndNewlines)`.
  - New: one `draftID = UUID()` per view model; `date = now()` at save time; `weather` from the provider.
  - Edit: keep `id`, `date` and `weather`, call `update`, and never call the weather provider.
  - Failure: `errorMessage = error.errorDescription`, `isSaving = false`, and the inputs are kept.
  - `save()` while `isSaving` is ignored.

- [x] **Step 1: Write the failing tests:**
  - `testNewModeWithoutMoodCannotSave`;
  - `testNewModeWithPreselectedMoodCanSave`;
  - `testSaveNewSendsAllFieldsWithWeather`: assert `repository.added.first` has mood, tags, trimmed note, `date == Fixtures.referenceDate` and `weather == fake.result`;
  - `testSaveNewWithoutWeatherStillSaves` (`result = nil`);
  - `testSaveSuccessEmitsDidFinish`;
  - `testDoubleSaveWhileWeatherPendingAddsOnce`: uses `pending`, calls `save()` twice, then sends a value → `added.count == 1` (Review Focus 3);
  - `testRetryAfterFailureReusesDraftId`;
  - `testSaveFailureShowsMessageAndKeepsInputs`;
  - `testDismissErrorClearsMessage`;
  - `testNoteIsTrimmedOnSave`;
  - `testWhitespaceOnlyNoteIsSavedEmpty`;
  - `testNoteIsCappedAt500CharactersWithoutSplittingEmoji` (Review Focus 2);
  - `testEditPreloadsFieldsAndTitle`;
  - `testEditCannotSaveUntilChanged`;
  - `testEditSaveKeepsIdDateWeatherAndCallsUpdate`;
  - `testEditNeverFetchesWeather`;
  - `testEditOfDeletedEntryShowsNotFound`: `nextResult = .failure(.notFound(id))` → message "This entry no longer exists.", `didFinish` not emitted (Review Focus 5);
  - `testOnAppearRequestsPermissionOnlyInNewMode`;
  - `testViewModelIsDeallocatedAfterSave`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/LogMoodViewModelTests`. Expected: FAIL.
- [x] **Step 3:** Implement. Pipeline: `weather.currentWeather().first().flatMap { repository.add(entry(with: $0)) }`, sinking with `[weak self]`.
- [x] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): LogMoodViewModel for new and edited entries`. (Olesia commits)

### Task 5: Presentation services (haptics, Reduce Motion, tilt)

**Files:**
- Create: `MoodJournal/Services/Feedback/HapticsPlaying.swift`, `MotionPreferences.swift`, `TiltProviding.swift`
- Create (tests): `MoodJournalTests/Fakes/FeedbackFakes.swift`
- Test: `MoodJournalTests/FeedbackServicesTests.swift`

**Interfaces:**
- Produces:
```swift
enum HapticEvent: Equatable { case success, selection, lightImpact }
protocol HapticsPlaying: AnyObject { func play(_ event: HapticEvent) }
final class UIKitHaptics: HapticsPlaying { init(view: UIView) }          // UIFeedbackGenerator(view:) family, prepare() ahead
protocol MotionPreferences: AnyObject { var isReduceMotionEnabled: Bool { get }; var changes: AnyPublisher<Bool, Never> { get } }
final class SystemMotionPreferences: MotionPreferences                     // UIAccessibility + reduceMotionStatusDidChangeNotification
protocol TiltProviding: AnyObject { var gravity: AnyPublisher<CGVector, Never> { get }; func start(); func stop() }
final class CoreMotionTiltProvider: TiltProviding { init(manager: CMMotionManager) }  // deviceMotion on .main, 1/30 s, dead-band 0.05, portrait mapping (g.x, -g.y)
final class NoTiltProvider: TiltProviding
```
- Fakes:
  - `SpyHaptics` with `events: [HapticEvent]`;
  - `FixedMotionPreferences(reduceMotion:)` with a `CurrentValueSubject`;
  - `FakeTiltProvider` with `send(_:)`, `isRunning`.
- [x] **Step 1: Write the failing tests:**
  - `testTiltDeadBandIgnoresTinyChanges`: test the pure helper `CoreMotionTiltProvider.shouldEmit(previous:next:) -> Bool` (threshold 0.05);
  - `testPortraitMapping`: the pure helper `CoreMotionTiltProvider.vector(x:y:)` returns `CGVector(dx: x, dy: -y)`;
  - `testNoTiltProviderNeverEmits`;
  - `testSystemMotionPreferencesReadsCurrentValue`: equals `UIAccessibility.isReduceMotionEnabled`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/FeedbackServicesTests`. Expected: FAIL.
- [x] **Step 3:** Implement. Create one `CMMotionManager` in `SceneDelegate` (Task 10). No `NSMotionUsageDescription` is needed (research item 7).
- [x] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): haptics, reduce-motion and tilt services behind protocols`. (Olesia commits)

### Task 6: Jar container — geometry, physics, Reduce Motion path

> **Risk task (ADR 006):** whether the segment boundary holds is unverified until it runs. Do Step 6 (simulator check) before moving on.

**Files:**
- Create: `MoodJournal/Views/Today/MoodContainerView.swift`, `JarGeometry.swift`, `JarView.swift`
- Test: `MoodJournalTests/JarGeometryTests.swift`, `MoodJournalTests/JarViewTests.swift`

**Interfaces:**
- Consumes: `JarUpdate`, `JarBall` (Task 2); `MoodBallView` (Task 1).
- Produces:
```swift
protocol MoodContainerView: UIView {
    func apply(_ update: JarUpdate, reduceMotion: Bool)
    func setTilt(_ gravity: CGVector)
}
struct JarGeometry: Equatable {
    init(bounds: CGRect)                       // jar centred, width min(230, 72% of bounds), lid 26 pt, corner radius 46
    var body: CGRect; var mouth: CGRect
    var collisionSegments: [(id: String, from: CGPoint, to: CGPoint)]   // left wall, 4 bottom-curve segments, right wall; top open
    func spawnPoint(index: Int, ballDiameter: CGFloat) -> CGPoint       // above the mouth, never intersecting a segment
    func restingSlot(index: Int, ballDiameter: CGFloat) -> CGPoint      // grid from the bottom up, for initial / reduce-motion placement
}
final class JarView: UIView, MoodContainerView {
    var ballViews: [UUID: MoodBallView] { get }   // read-only, for tests
    var isPhysicsActive: Bool { get }             // animator has behaviors
}
```
- Behaviour:
  - `isInitial` → remove all balls and place them at `restingSlot` with a 0.25 s cross-fade, no physics.
  - Inserted → spawn at `spawnPoint` and add to gravity, collision and item behaviors (elasticity 0.35, friction 0.2, resistance 0.4, `allowsRotation = false`). With `reduceMotion` → `restingSlot` + fade-in.
  - Removed → shrink to 0.1 and fade for 0.25 s, then remove from every behavior and from the superview.
  - Changed → `UIView.transition(.transitionCrossDissolve)` and set `mood`.
  - Boundaries are rebuilt in `layoutSubviews` only when the bounds change.
  - `action` closures capture `[weak self]`.
  - The glass body and lid are drawn with `CAShapeLayer`.
  - Accessibility: `accessibilityIdentifier = "today.jar"` and one element with the label `"Today, N entries: Good, Bad, Great"`, or `"Today, no entries yet"`.
- [x] **Step 1: Write the failing tests:**
  - `JarGeometryTests`:
    - `testSegmentsLeaveTopOpen`: no segment has both endpoints at `body.minY`;
    - `testSpawnPointIsAboveMouthAndInsideWidth`;
    - `testRestingSlotsStayInsideBody`: 24 slots inside `body.insetBy(ballRadius)`;
    - `testGeometryScalesWithBounds`.
  - `JarViewTests`, with the view in a 360×300 frame inside a `UIWindow`:
    - `testInitialUpdatePlacesBallsWithoutPhysics`;
    - `testInsertAddsBallToPhysics`;
    - `testInsertWithReduceMotionAddsNoPhysics`;
    - `testRemovedBallIsRemovedAfterAnimation`: wait with an `XCTestExpectation` on the completion, not `sleep`;
    - `testChangedBallTakesNewMood`;
    - `testAccessibilityLabelListsMoods`;
    - `testJarViewIsDeallocatedAfterUpdates`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/JarGeometryTests -only-testing:MoodJournalTests/JarViewTests`. Expected: FAIL.
- [x] **Step 3:** Implement `JarGeometry`, then `JarView`.
- [x] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): JarView with segment collision boundary and reduce-motion path`. (Olesia commits)
- [x] **Step 6: Simulator check.** (Replaced by the controller with the automated `testDroppedBallsSettleInsideJar` and `testFullJarSettlesBelowRimAtMinimumHeight`, each 10/10 green, plus a rendered snapshot.)
  1. Temporarily set the Log tab root to a bare view controller hosting `JarView` that applies one insert per tap.
  2. Run on the iPhone 17 Pro simulator and drop 30 balls.
  3. Expected: none escape through the walls or the bottom, and they settle within about 2 s.
  4. Tune elasticity and gravity if needed, then **revert** the temporary wiring.
  5. Note the result in `AGENT_WORKLOG.md`.

### Task 7: Small components — mood picker, tag chips, latest card

**Files:**
- Create: `MoodJournal/Views/Components/MoodPickerView.swift`, `TagChipsView.swift`, `MoodJournal/Views/Today/LatestEntryCardView.swift`
- Test: `MoodJournalTests/ComponentViewsTests.swift`

**Interfaces:**
- Consumes: `MoodBallView`, `Theme`, `HapticsPlaying` (Tasks 1 and 5).
- Produces:
  - `MoodPickerView`:
    - `init(idPrefix: String, haptics: HapticsPlaying, motion: MotionPreferences)`, where `idPrefix` is `"today.mood"` or `"form.mood"`;
    - `var onSelect: ((MoodLevel) -> Void)?`, `var selected: MoodLevel?`, `var isEnabled: Bool`;
    - a spring pop on tap (`usingSpringWithDamping: 0.5`, 0.35 s), skipped when Reduce Motion is on, plus `.lightImpact`;
    - wraps to two rows at accessibility text sizes.
  - `TagChipsView`:
    - `init(haptics: HapticsPlaying)`;
    - `var onToggle: ((MoodTag) -> Void)?`;
    - `func render(selected: Set<MoodTag>, tint: UIColor)`;
    - chips are `UIButton`s with ids `form.tag.<rawValue>`, the `.button` trait plus `.selected` when on, and `.selection` haptic;
    - wraps across lines.
  - `LatestEntryCardView`:
    - `func render(_ entry: MoodEntry?, phase: TodayState.Phase)`;
    - `var onTap: (() -> Void)?`;
    - id `today.latest`;
    - texts: empty `"Tap a mood above to log how you feel."`, failed = the phase message, otherwise title, `"Work, Sport · 4:17 PM"` and an SF Symbol for the weather if present;
    - label `"Latest: Good, Work and Sport, 4:17 PM. Edit"`.
- [x] **Step 1: Write the failing tests:**
  - `testPickerHasFiveButtonsWithIdentifiers`;
  - `testPickerTapCallsOnSelectAndPlaysHaptic` (`sendActions(for: .touchUpInside)`);
  - `testDisabledPickerDoesNotSelect`;
  - `testSelectedPickerButtonHasSelectedTrait`;
  - `testChipsToggleAndSelectedTrait`;
  - `testLatestCardEmptyText`;
  - `testLatestCardReadFailedText`;
  - `testLatestCardAccessibilityLabel`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/ComponentViewsTests`. Expected: FAIL.
- [x] **Step 3:** Implement.
- [x] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): mood picker, tag chips and latest-entry card`. (Olesia commits)

### Task 8: Entry form screen and factory

**Files:**
- Create: `MoodJournal/Views/EntryForm/EntryFormViewController.swift`, `EntryFormFactory.swift`
- Test: `MoodJournalTests/EntryFormViewControllerTests.swift`

**Interfaces:**
- Consumes: `LogMoodViewModel` (Task 4), `MoodPickerView`, `TagChipsView` (Task 7), `MoodBallView` (Task 1), `HapticsPlaying` and `MotionPreferences` (Task 5).
- Produces:
  - `typealias EntryFormFactory = (EntryFormMode) -> UIViewController`
  - `enum EntryForm { static func makeFactory(repository: MoodRepository, weatherProvider: CurrentWeatherProviding, motion: MotionPreferences) -> EntryFormFactory }`
    - returns a `UINavigationController` wrapping the form;
    - sheet detents `[.large()]`, grabber visible;
    - the `UIAdaptivePresentationControllerDelegate` is the form view controller.
  - `final class EntryFormViewController: UIViewController, UIAdaptivePresentationControllerDelegate, UITextViewDelegate`, with `init(viewModel: LogMoodViewModel, haptics: HapticsPlaying, motion: MotionPreferences)`
  - `var onDismiss: (() -> Void)?`. The presenter uses it to call `setJarVisible(true)`. It fires on Save, Cancel/Discard and swipe-down (`presentationControllerDidDismiss`).
- Layout and behaviour:
  - nav bar: Cancel `form.cancel`, title from state, Save `form.save` (bold);
  - content: large hero `MoodBallView` + title, `MoodPickerView("form.mood")`, `TagChipsView`, and `UITextView` `form.note` pinned to `keyboardLayoutGuide`;
  - errors show as an inline label `form.error` with a Dismiss action;
  - `isModalInPresentation = state.hasChanges`;
  - Cancel or a swipe with changes → action sheet with "Discard Changes" (destructive) and "Keep Editing" (cancel), with a `sourceView` set for iPad;
  - on `didFinish`: `haptics.play(.success)`, then dismiss;
  - `viewDidAppear` → `viewModel.onAppear()`.
- [x] **Step 1: Write the failing tests** (`loadViewIfNeeded`, `MockMoodRepository`, `FakeWeatherProvider`, `SpyHaptics`):
  - `testSaveButtonReflectsCanSave`;
  - `testTitleForNewAndEdit`;
  - `testTypingUpdatesViewModelNote`;
  - `testModalInPresentationFollowsHasChanges`;
  - `testSuccessfulSavePlaysSuccessHaptic`;
  - `testErrorLabelShowsMessage`;
  - `testIdentifiersPresent`;
  - `testFactoryBuildsNavigationControllerWithForm`;
  - `testFormIsDeallocatedAfterDismissal`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/EntryFormViewControllerTests`. Expected: FAIL.
- [x] **Step 3:** Implement. One `viewModel.$state.sink { [weak self] in self?.render($0) }` (ADR 004).
- [x] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): entry form screen, discard confirmation and EntryFormFactory`. (Olesia commits)

### Task 9: Today screen

**Files:**
- Create: `MoodJournal/Views/Today/TodayViewController.swift`
- Test: `MoodJournalTests/TodayViewControllerTests.swift`

**Interfaces:**
- Consumes: `TodayViewModel` (Task 3), `MoodContainerView` (Task 6), `MoodPickerView` and `LatestEntryCardView` (Task 7), `EntryFormFactory` (Task 8), and the services from Task 5.
- Produces: `final class TodayViewController: UIViewController` with
  `init(viewModel: TodayViewModel, container: MoodContainerView, makeEntryForm: @escaping EntryFormFactory, haptics: HapticsPlaying, motion: MotionPreferences, tilt: TiltProviding)`
- Behaviour:
  - Large title "Today", with `Theme.background`.
  - Binds `state` to the picker (`isEnabled = canLog`), the latest card and the jar accessibility label. Binds `jarUpdates` to `container.apply(_, reduceMotion: motion.isReduceMotionEnabled)`.
  - Picker select → `setJarVisible(false)`, then present `makeEntryForm(.new(mood))`. The form's `onDismiss` → `setJarVisible(true)`.
  - Card tap with a `latest` entry → `makeEntryForm(.edit(latest))`, same visibility handling.
  - `viewDidAppear`: `setJarVisible(true)` and `tilt.start()` (unless Reduce Motion is on).
  - `viewWillDisappear`: `setJarVisible(false)` and `tilt.stop()`.
  - Tilt gravity → `container.setTilt`.
- [x] **Step 1: Write the failing tests.** Use a fake factory returning a plain `UIViewController` and recording modes, and put the view controller in a `UIWindow` so `present` works.
  - `testPickerDisabledWhileLoading` (Review Focus 4);
  - `testSelectingMoodPresentsNewForm`;
  - `testTappingLatestPresentsEditForm`;
  - `testJarHiddenWhileFormIsPresented`: after select, inserting via the repository does not call the container's `apply` until the form's `onDismiss` runs. Use a `SpyContainer: UIView, MoodContainerView`;
  - `testTiltStartsOnAppearAndStopsOnDisappear`;
  - `testTiltNotStartedWithReduceMotion`;
  - `testViewControllerIsDeallocated`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/TodayViewControllerTests`. Expected: FAIL.
- [x] **Step 3:** Implement. A `UIScrollView` wraps the stack (jar with a minimum height of 260, picker card, latest card) for Dynamic Type.
- [x] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(log): Today screen wiring jar, picker, latest card and form`. (Olesia commits)

### Task 10: App wiring, integration and UI tests

**Files:**
- Modify: `MoodJournal/App/SceneDelegate.swift`
- Test: `MoodJournalTests/LogFlowIntegrationTests.swift`, `MoodJournalUITests/LogMoodUITests.swift`

**Interfaces:**
- Consumes: everything above, plus `AppServices` (team).
- Produces: `static func makeTabBarController(services: AppServices, makeEntryForm: @escaping EntryFormFactory, motionManager: CMMotionManager) -> UITabBarController` (ADR 009).
  - Only the Log tab changes: `TodayViewController` with `JarView`, `SystemMotionPreferences`, `UIKitHaptics` and `CoreMotionTiltProvider`, plus `dayChanges` from `NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)`.
  - The `nav.log` id and the "Log" title stay.
  - `SceneDelegate` stores `makeEntryForm` in a property for History to use later.
- [x] **Step 1: Write the failing integration test** `testSavingInFormMakesTodayEmitInsert`:
  - real `FileMoodRepository(directory: Fixtures.temporaryFolder())`, a `TodayViewModel` set to visible, a `LogMoodViewModel(.new(.good))` with `FakeWeatherProvider`;
  - `save()`, then `awaitValue(today.jarUpdates) { $0.inserted.count == 1 }` is not nil.
- [x] **Step 2: Write the UI tests** (`MoodJournalUITestCase`, `launchApp()`, which passes `-resetData -disableWeather`):
  - `testLogMoodWithTagAndNoteShowsBallAndLatestCard`: tap `today.mood.4`, `form.tag.work`, type into `form.note`, tap `form.save` → `form.save` disappears, and the `today.latest` label contains "Good";
  - `testCancelWithChangesAsksToDiscard`: open the form, type a note, Cancel → the "Discard Changes" button exists, tap it → the form is gone;
  - `testEditFromLatestCardChangesMood`: log Good, tap `today.latest`, tap `form.mood.2`, save → the latest label contains "Bad".
- [x] **Step 3:** Run with `-only-testing:MoodJournalTests/LogFlowIntegrationTests -only-testing:MoodJournalUITests/LogMoodUITests`. Expected: FAIL.
- [x] **Step 4:** Modify `SceneDelegate` as specified.
- [x] **Step 5:** Run them again, plus `-only-testing:MoodJournalUITests/AppShellUITests`. Expected: PASS.
- [ ] **Step 6:** Commit: `feat(log): wire Log tab in SceneDelegate; integration and UI tests`. (Olesia commits)

## Mood & Weather and tab placeholders (added 2026-12-13)

> Spec: [`specs/2026-12-13-mood-weather-design.md`](specs/2026-12-13-mood-weather-design.md) (approved by Olesia) · ADRs 014–016. **Run order: after Task 10, before Task 11.** Task 12's coverage and docs then include these files.
> Extra constraints:
> - identifiers `insights.moodWeather`, `nav.settings`, `moodWeather.page.<condition>`, `moodWeather.selector.<condition>`, `moodWeather.chart`, `moodWeather.empty`;
> - fixed condition order Clear, Cloudy, Rain, Snow, Fog, Storm;
> - temperature bins of 2 °C (`floor(t/2)*2`);
> - "best" needs ≥ 3 entries;
> - headline "You feel best on <clear|cloudy|rainy|snowy|foggy|stormy> days";
> - empty text "Mood & Weather fills in as you log moods. Weather is added automatically when location access is allowed.";
> - empty page "No <adjective> days logged yet";
> - chart with < 2 points shows "Not enough data yet";
> - text contrast ≥ 4.5:1 on every page background.

### Task W1: Mood & Weather calculator and colour blend (pure)

**Files:**
- Create: `MoodJournal/ViewModels/MoodWeather/MoodWeatherCalculator.swift`, `MoodJournal/ViewModels/MoodWeather/ColorBlend.swift`
- Test: `MoodJournalTests/MoodWeatherCalculatorTests.swift`

**Interfaces:**
- Produces (all `nonisolated`, Foundation only):
```swift
struct WeatherSummary: Equatable { let condition: WeatherSnapshot.Condition; let count: Int; let averageMood: Double?; let roundedMood: MoodLevel? }
struct TemperaturePoint: Equatable { let bucketStart: Double; let averageMood: Double; let count: Int }
enum MoodWeatherCalculator {
    static let order: [WeatherSnapshot.Condition]                    // [.clear, .cloudy, .rain, .snow, .fog, .storm]
    static func summaries(_ entries: [MoodEntry]) -> [WeatherSummary]
    static func temperatureCurve(_ entries: [MoodEntry]) -> [TemperaturePoint]
    static func bestCondition(_ summaries: [WeatherSummary]) -> WeatherSnapshot.Condition?
    static func adjective(_ c: WeatherSnapshot.Condition) -> String  // clear cloudy rainy snowy foggy stormy
}
struct RGBA: Equatable { var r, g, b, a: Double }
func blend(_ a: RGBA, _ b: RGBA, t: Double) -> RGBA                // t clamped to 0…1
```
- [x] **Step 1: Write the failing tests:**
  - `testAlwaysSixConditionsInOrder`;
  - `testEntriesWithoutWeatherIgnored`;
  - `testAverageAndHalfUpRounding`: moods 3 and 4 give 3.5 → `.good`;
  - `testEmptyConditionHasNilAverage`;
  - `testTemperatureBins`: −5.9 → −6, −0.1 → −2, 1.9 → 0;
  - `testCurveSortedAndOnlyNonEmptyBins`;
  - `testBestNeedsAtLeastThreeEntries`;
  - `testBestTieUsesFixedOrder`;
  - `testBestNilWhenNoneQualifies`;
  - `testAdjectives`;
  - `testBlendEndpointsMidpointAndClamp`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/MoodWeatherCalculatorTests`. Expected: FAIL.
- [x] **Step 3:** Implement.
- [x] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(weather): mood by weather calculator and colour blend` (no commit). (Olesia commits)

### Task W2: MoodWeatherViewModel

**Files:**
- Create: `MoodJournal/ViewModels/MoodWeather/MoodWeatherViewModel.swift`
- Test: `MoodJournalTests/MoodWeatherViewModelTests.swift`

**Interfaces:**
- Consumes: W1, `MoodRepository` (team).
- Produces: `MoodWeatherState` and `MoodWeatherViewModel(repository:)` with `select(index:)`, exactly as spec §4.2.
  - `headline` uses `adjective`.
  - The initial `selectedIndex` follows spec §8: best, else the first with data, else 0. It is computed on the first emission only; later emissions keep the user's selection.
- [x] **Step 1: Write the failing tests** (`MockMoodRepository`, entries with weather built via `Fixtures.entry` plus `weather`):
  - `testLoadingUntilFirstEmission`;
  - `testEmptyWhenNoWeather`;
  - `testPagesAlwaysSix`;
  - `testHeadlineForBestCondition`;
  - `testNoHeadlineWithoutQualifyingCondition`;
  - `testInitialSelectionIsBest`;
  - `testInitialSelectionFallsBackToFirstWithData`;
  - `testSelectionKeptOnLaterEmission`;
  - `testSelectClampsIndex`;
  - `testViewModelIsDeallocated`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/MoodWeatherViewModelTests`. Expected: FAIL.
- [x] **Step 3:** Implement with one `sink { [weak self] }` and no `receive(on:)`.
- [x] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(weather): MoodWeatherViewModel`. (Olesia commits)

### Task W3: Weather components — glossy symbol, animated sky, temperature chart

**Files:**
- Create: `MoodJournal/Views/MoodWeather/GlossySymbolView.swift`, `WeatherSkyView.swift`, `TemperatureChartView.swift`, `WeatherStyle.swift`
- Test: `MoodJournalTests/WeatherComponentsTests.swift`

**Interfaces:**
- Consumes: W1 types, `MotionPreferences` (Task 5), `MoodLevel+Color` (Task 1).
- Produces:
  - `enum WeatherStyle`:
    - `static func symbolName(_:) -> String`, using the spec symbols;
    - `static func background(_:) -> UIColor`, dynamic light/dark;
    - `static func textColor(_:) -> UIColor`;
    - `static func rgba(_:, traits:) -> RGBA`, for the blend.
  - `final class GlossySymbolView: UIView`: `init(symbolName: String, pointSize: CGFloat)`. The symbol is a mask over a radial `CAGradientLayer` (start `(0.35, 0.3)`, end `(1.1, 1.1)`), and colours resolve in `layoutSubviews`.
  - `final class WeatherSkyView: UIView`:
    - `init(condition:)`;
    - `func setAnimating(_ on: Bool, reduceMotion: Bool)`;
    - when off, or when Reduce Motion is on, every emitter cell's `birthRate = 0` and no `CABasicAnimation` keys are present.
  - `final class TemperatureChartView: UIView`:
    - `func render(_ points: [TemperaturePoint])`;
    - shows "Not enough data yet" with < 2 points;
    - one dot layer per point;
    - accessibility label "Your mood is highest around N °C";
    - id `moodWeather.chart`.
- [x] **Step 1: Write the failing tests:**
  - `testSymbolNamesForAllConditions`;
  - `testTextContrastAtLeast4_5OnEveryBackgroundLightAndDark`;
  - `testSkyAnimatingAddsEmitterBirth`;
  - `testSkyReduceMotionHasNoBirthAndNoAnimations`;
  - `testSkyStoppedHasNoBirth`;
  - `testChartNotEnoughData`;
  - `testChartDotPerPoint`;
  - `testChartAccessibilityLabel`;
  - `testComponentsAreDeallocated`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/WeatherComponentsTests`. Expected: FAIL.
- [x] **Step 3:** Implement:
  - emitters: rain, snow and fog as particles; storm = rain plus a flash keyframe on an overlay;
  - clear = slow ray rotation; cloudy = a drifting cloud symbol.
- [x] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(weather): glossy symbols, animated sky and temperature chart`. (Olesia commits)

### Task W4: Mood & Weather screen

**Files:**
- Create: `MoodJournal/Views/MoodWeather/MoodWeatherViewController.swift`, `WeatherPageCell.swift`, `WeatherSelectorView.swift`
- Test: `MoodJournalTests/MoodWeatherViewControllerTests.swift`

**Interfaces:**
- Consumes: W2, W3, `MoodBallView` (Task 1), `MotionPreferences` (Task 5).
- Produces:
  - `final class MoodWeatherViewController: UIViewController` with `init(viewModel: MoodWeatherViewModel, motion: MotionPreferences)`;
  - `typealias MoodWeatherFactory = () -> UIViewController`;
  - `enum MoodWeather { static func makeFactory(repository: MoodRepository, motion: MotionPreferences) -> MoodWeatherFactory }`.
- Behaviour per spec §4.3:
  - horizontal paging collection view with one `WeatherPageCell` per condition (`moodWeather.page.<condition>`);
  - `scrollViewDidScroll` → background `blend` between neighbours, and the selector highlight follows;
  - `scrollViewDidEndDecelerating` → `viewModel.select(index:)`;
  - selector tap → `scrollToItem`;
  - only the visible page's sky animates;
  - empty state label `moodWeather.empty`;
  - activity indicator while loading;
  - the headline label sits above the pages.
- [x] **Step 1: Write the failing tests:**
  - `testSixPages`;
  - `testSelectorFollowsProgrammaticScroll`;
  - `testSelectorTapScrollsAndSelects`;
  - `testBackgroundBlendsMidScroll`: at half a page the colour equals `blend(page0, page1, 0.5)`;
  - `testEmptyStateShown`;
  - `testLoadingIndicatorShown`;
  - `testOnlyVisibleSkyAnimates`;
  - `testReduceMotionNoSkyAnimation`;
  - `testIdentifiersPresent`;
  - `testViewControllerIsDeallocated`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/MoodWeatherViewControllerTests`. Expected: FAIL.
- [x] **Step 3:** Implement.
- [x] **Step 4:** Run. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(weather): Mood & Weather screen with paging skies`. (Olesia commits)

### Task W5: Tab placeholders, Insights card and wiring

**Files:**
- Create: `MoodJournal/Views/Placeholders/InsightsPlaceholderViewController.swift`
- Modify: `MoodJournal/App/SceneDelegate.swift` (4 tabs, `makeMoodWeather`), `MoodJournalUITests/AppShellUITests.swift` (4 tabs)
- Test: `MoodJournalTests/InsightsPlaceholderViewControllerTests.swift`, `MoodJournalUITests/MoodWeatherUITests.swift`

**Interfaces:**
- Consumes: W4 `MoodWeather.makeFactory`, Task 10's `makeTabBarController(services:makeEntryForm:motionManager:)`, Member 1's `PlaceholderViewController(title:)`.
- Produces:
  - `final class InsightsPlaceholderViewController: UIViewController` with `init(makeMoodWeather: @escaping MoodWeatherFactory)`:
    - title "Insights";
    - "Coming soon" secondary text;
    - a card button "Mood & Weather" with a chevron (`insights.moodWeather`) that pushes `makeMoodWeather()`.
  - Tabs:
    1. Log (real);
    2. History (`PlaceholderViewController`);
    3. Insights (`InsightsPlaceholderViewController`);
    4. Settings (`PlaceholderViewController`, `gearshape`, `nav.settings`).
  - `makeTabBarController` gains the `makeMoodWeather` parameter.
- [x] **Step 1: Write the failing tests:**
  - `testCardPushesFactoryViewController` (inside a `UINavigationController`);
  - `testCardIdentifierAndLabel`;
  - `testPlaceholderIsDeallocated`;
  - UI tests:
    - `AppShellUITests.testAllFourTabsCanBeOpened`;
    - `MoodWeatherUITests.testInsightsCardOpensMoodWeather`;
    - `MoodWeatherUITests.testEmptyStateAfterReset`.
- [x] **Step 2:** Run `-only-testing:MoodJournalTests/InsightsPlaceholderViewControllerTests -only-testing:MoodJournalUITests/MoodWeatherUITests -only-testing:MoodJournalUITests/AppShellUITests`. Expected: FAIL.
- [x] **Step 3:** Implement and wire.
- [x] **Step 4:** Run, plus `LogMoodUITests`. Expected: PASS. Full suite and memory script.
- [ ] **Step 5:** Report with `feat(app): tab placeholders and Insights entry to Mood & Weather`. (Olesia commits)

### Task 11: Polish — shimmer, accessibility pass, manual checks

**Files:**
- Modify: `MoodBallView.swift` (shimmer), `JarView.swift` (shimmer on idle balls)
- Test: `MoodJournalTests/MoodBallViewTests.swift` (extend)

- [x] **Step 1: Write the failing tests:**
  - `testShimmerAddsAnimationWhenOn`: layer animation key `"shimmer"` exists;
  - `testShimmerOffWithReduceMotion`: `JarView` never calls `setShimmering(true)` when `reduceMotion` is passed.
- [x] **Step 2:** Run. Expected: FAIL.
- [x] **Step 3:** Implement the shimmer: animate `locations` on a diagonal highlight, 2.4 s, repeat forever, re-added in `didMoveToWindow`.
- [x] **Step 4:** Run. Expected: PASS.
- [x] **Step 5: Manual checks on the simulator**, with a screenshot of each saved to `docs/olesia/screenshots/`:
  - light mode;
  - dark mode;
  - largest accessibility text size (Environment Overrides);
  - Reduce Motion on;
  - VoiceOver reading the jar and the latest card (Accessibility Inspector).
- [ ] **Step 6:** Commit: `feat(log): shimmer and accessibility polish; screenshots`. (Olesia commits)

### Task 12: Coverage, leak check, docs, PR

**Files:**
- Create: `docs/olesia/COVERAGE.md`
- Modify: `docs/koalla05/LEAK_CHECK.md` (Member 2 row), `docs/WORK_DISTRIBUTION.md` (rows 8 and 9 → ✅ after merge), `docs/olesia/AGENT_WORKLOG.md`, `docs/olesia/PLAN.md` (ticks)

- [x] **Step 1:** Run the full suite with coverage:
  `xcodebuild test -project MoodJournal.xcodeproj -scheme MoodJournal -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -enableCodeCoverage YES -parallel-testing-enabled NO -resultBundlePath /tmp/log.xcresult`
  Expected: `** TEST SUCCEEDED **`.
- [x] **Step 2:** Run `xcrun xccov view --report --files-for-target MoodJournal.app /tmp/log.xcresult` and filter to the Member 2 files. Targets: view models ≥ 90 %, views ≥ 60 %. Write the table and the command into `COVERAGE.md`. If a file is below target, add a behaviour test for it and re-run.
- [x] **Step 3: Memory Graph run.** (Done with `leaks` and `heap` on the simulator app after a scripted UI flow, because agents cannot use the Memory Graph GUI. Results are in `docs/koalla05/LEAK_CHECK.md`; no screenshot.)
  1. Open and close the form 5 times.
  2. Check that no `EntryFormViewController` or `LogMoodViewModel` remains in the Memory Graph.
  3. Save a screenshot to `docs/olesia/screenshots/memory-graph.png`.
  4. Fill in the Member 2 row in `LEAK_CHECK.md`.
- [ ] **Step 4:** Update `AGENT_WORKLOG.md` and tick `PLAN.md`. Commit: `docs(log): coverage report, leak check and worklog`. (docs done; Olesia commits)
- [ ] **Step 5:** (Olesia pushes and opens the PR; ready text in `docs/olesia/COMMITS.md`.) Before pushing, send the ADR 009 message to Member 3 and Member 4. Then push and open a PR into `dev` with summary, ADR list, how to test, coverage table and screenshots. The merge uses "Create a merge commit". (Olesia commits)
