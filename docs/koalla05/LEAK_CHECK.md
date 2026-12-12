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
| Log a mood (tab root) | Member 2 | ☐ VM | n/a (tab root) | n/a (tab root) | ☐ 1 instance | |
| Edit an entry (pushed/presented) | Member 2 | ☐ VM ☐ VC | ☐ | ☐ | ☐ 0 after close | |
| History list, search, filter (tab root) | Member 3 | ☐ VM | n/a | n/a | ☐ 1 instance | |
| Delete an entry (swipe) | Member 3 | — | — | — | ☐ no leftover cells | |
| Insights (tab root) | Member 4 | ☐ VM | n/a | n/a | ☐ 1 instance | |
| Settings (pushed/presented) | Member 4 | ☐ VM ☐ VC | ☐ | ☐ | ☐ 0 after close | |
| Data layer: repositories, weather provider | Member 1 | ✅ | — | — | ☐ 1 instance each | `LeakCheckingTests` |
| Placeholder screens | Member 1 | ✅ VC | — | — | — | delete once real screens exist |

Done when every box is ticked and the screenshot is saved.
