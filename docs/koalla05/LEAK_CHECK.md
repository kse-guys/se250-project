# Leak check — how to prove every screen is freed

Owner: Member 1 (milestone 9). Each member does steps 1–2 for their own screen while building it. Member 1 runs steps 3–5 for the whole app at the end, and every result goes in the table at the bottom.

This is the evidence for the rubric's memory row: "proper use of memory management (weak/unowned references, deallocation)".

## The rules (from ADR 001)

1. Every Combine `sink` and escaping closure that uses `self` starts with `[weak self]`.
2. Never `assign(to: \.x, on: self)`, because it keeps `self` alive. Use `assign(to: &$x)`, or `sink { [weak self] in self?.x = $0 }`. **CI fails the build if this appears** (`scripts/check-memory-rules.sh`).
3. Delegates and back-references (for example a coordinator) are `weak var`.
4. Store subscriptions in the view controller's or view model's own `Set<AnyCancellable>`, so they die with it.
5. Don't add `receive(on:)` to the repository's publishers; they already deliver on main (ADR 003).

## Step 1 — Add a deinit log (one line, every class)

```swift
deinit { Lifecycle.logDeinit(self) }
```

Add it to every view controller, view model and service you write. It only logs in Debug builds.

## Step 2 — Add one deallocation unit test per view model and per pushed or presented view controller

```swift
@MainActor
final class LogMoodViewModelTests: XCTestCase {
    func testViewModelIsDeallocated() {
        assertDeallocated({ LogMoodViewModel(repository: MockMoodRepository(), weather: NoWeatherProvider()) }) { viewModel in
            viewModel.select(mood: .good)   // exercise the bindings that could form a cycle
            viewModel.save()
        }
    }
}

func testEditViewControllerIsDeallocated() {
    assertDeallocated({ EditEntryViewController(viewModel: …) }) { $0.loadViewIfNeeded() }
}
```

- `assertDeallocated` is in `MoodJournalTests/LeakChecking.swift`. It waits up to 1 s for pending main-queue work, then fails with a hint if the object is still alive.
- `LeakCheckingTests.testReportsARetainCycle` shows it catching a real Combine cycle.
- Use `MockMoodRepository` and `NoWeatherProvider`, so no file or network is involved.

## Step 3 — Watch the deinit logs while using the app (Member 1)

1. Run the app in Debug with `-seedDemoData` (enable it in the scheme's arguments).
2. In the Xcode console, filter by `deinit`.
3. For each flow in the table below, open the screen, close it, and check that **both** its view controller and its view model print `deinit`.
4. The three tab-root screens (Log, History, Insights) live as long as the app. They are **not** expected to print `deinit`.

## Step 4 — Memory Graph (Member 1)

1. Run the app, then go through every flow in the table twice. Opening a screen twice shows a leak as *two* live instances.
2. In Xcode: **Debug ▸ Debug Memory Graph**.
3. Check the left sidebar for:
   - purple "!" leak markers: there should be none;
   - our types (`…ViewController`, `…ViewModel`): at most **one** instance each for the tab roots, and **zero** for closed pushed or presented screens.
4. If something leaked, select it and read the reference path to see who keeps it alive.
5. **Screenshot** the graph with the filter set to `MoodJournal` for the slides. Save it as `docs/koalla05/evidence/memory-graph.png`.

## Step 5 — Optional: Instruments ▸ Leaks

Product ▸ Profile ▸ Leaks, then repeat the flows. The goal is a green track (no leaks). A screenshot is a nice extra for the backup slide.

## Results

| Flow | Owner | deinit test | VC deinit logged | VM deinit logged | Memory Graph | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| Log a mood (tab root: Today) | Member 2 | ✅ `TodayViewModelTests`, `TodayViewControllerTests`, `JarViewTests` (VM, VC, container) | n/a (tab root) | n/a (tab root) | ☐ 1 instance | CLI (`heap`, see below): ✅ 1 `TodayViewController`, 1 `TodayViewModel` |
| Entry form: new and edit (presented) | Member 2 | ✅ `EntryFormViewControllerTests.testFormIsDeallocatedAfterDismissal`, `testFactoryFormIsDeallocated` (VC, VM, and the form's `view`), `LogMoodViewModelTests` | ✅ by test | ✅ by test | ☐ 0 after close | CLI (`heap`, see below): ✅ 0 `EntryFormViewController`, 0 `LogMoodViewModel` after 5 open/close and 3 saves. Haptics generators are tied to the form's view; a weak reference to the view becomes nil after the navigation controller is released, so there is no cycle |
| Mood & Weather (pushed from Insights) | Member 2 | ✅ `MoodWeatherViewModelTests`, `MoodWeatherViewControllerTests`, `WeatherComponentsTests` | ✅ by test | ✅ by test | ☐ 0 after close | CLI (`heap`, see below): ✅ 0 `MoodWeatherViewController`, 0 `MoodWeatherViewModel` after 3 push/pop |
| History calendar (child of the History tab root) | Member 3 | ✅ `MoodCalendarTests.testViewModelIsDeallocated`; `HistoryViewControllerTests.testControllerAndViewModelAreDeallocated` switches to the calendar first | n/a (tab root) | n/a (tab root) | ☐ 1 instance | Lives as long as History |
| History list, search, filter (tab root) | Member 3 | ✅ `HistoryViewModelTests.testViewModelIsDeallocatedWhilePublishersAreStillAlive`, `HistoryViewControllerTests.testControllerAndViewModelAreDeallocated` | n/a (tab root) | n/a (tab root) | ☐ 1 instance | The edit form opened from History is the same factory form as Log, covered by its row |
| Delete an entry (swipe) | Member 3 | ✅ deletes run inside the VM test above; the swipe handler captures `[weak self]` | — | — | ☐ no leftover cells | |
| Insights (tab root) | Member 4 | ☐ VM | n/a | n/a | ☐ 1 instance | |
| Settings (pushed/presented) | Member 4 | ☐ VM ☐ VC | ☐ | ☐ | ☐ 0 after close | |
| Data layer: repositories, weather provider | Member 1 | ✅ | — | — | ☐ 1 instance each | `LeakCheckingTests` |
| Placeholder screens | Member 1 | ✅ VC | — | — | — | delete once real screens exist |

Done when every box is ticked and the screenshot is saved.

### Member 2 run (2026-12-13, no Memory Graph GUI)

The Memory Graph needs Xcode's GUI, so the same evidence was collected from the command line on the iPhone 17 Pro simulator, with a Debug build launched with `-resetData -disableWeather`.

Scripted UI flow (a temporary XCUITest, not kept): open the form from Today and cancel it 5 times, log 3 moods (open, tap Save), then open Insights ▸ Mood & Weather and go back 3 times, and return to Today. Then, on the app's process (`pgrep -f "MoodJournal.app/MoodJournal"`). Main evidence first:

```
$ heap <pid>      # filtered to our screens
1  TodayViewController          1  TodayViewModel          1  JarView
1  MoodPickerView               1  UIKitHaptics            1  InsightsPlaceholderViewController
(no EntryFormViewController, LogMoodViewModel, MoodWeatherViewController or MoodWeatherViewModel instance)

$ leaks <pid>      # supporting only, see the caveat
Process <pid>: 119836 nodes malloced for 15935 KB
Process <pid>: 0 leaks for 0 total leaked bytes.
```

Notes:
- `leaks` prints "Process is not debuggable ... restricted" for simulator apps on this Mac, so the "0 leaks" result could not be confirmed as a full scan. The main evidence is the `heap` instance counts above plus the `assertDeallocated` tests.
- The one `UIKitHaptics` and the one `MoodPickerView` belong to the tab-root Today screen and its picker (the haptics object is created once in `SceneDelegate`).
- Member 1 still runs the Memory Graph screenshot for the slides (`docs/koalla05/evidence/memory-graph.png`).
