# Slide notes — Member 1: data layer

Draft for the final presentation (2–3 slides plus a backup). Numbers are as of 2026-12-12 (after the code review), before integration. Update them from the final CI coverage report.

---

## Slide 1 — What I built: the data layer under every screen

**On the slide**

```
 Log VC ─┐      History VC ─┐      Insights VC ─┐          (Views: UIKit)
         ▼                  ▼                   ▼
 LogMoodViewModel   HistoryViewModel   InsightsViewModel     (no UIKit)
         └──────────────┬───┴───────────────────┘
                        ▼   entriesPublisher (Combine, main queue)
                 «protocol» MoodRepository  ◄── MockMoodRepository (tests)
                        │                   ◄── InMemoryMoodRepository (early screens)
                        ▼
               FileMoodRepository ── serial DispatchQueue ──► entries.json
                                                              (Application Support)
 Log VM ──► CurrentWeatherProvider ──► CoreLocation ──► Open-Meteo API
```

- One `MoodRepository` protocol: a live list of entries plus add / update / delete. Every screen codes against it.
- All three screens refresh automatically from one Combine stream. No "reload on appear".
- File storage: JSON, atomic writes, corrupt-file backup, never overwrites data it could not read.
- Extra: weather is recorded with each mood (location → Open-Meteo, 5 s timeout, coordinates rounded to about 1 km).

**Say:** "Everything below the view models is mine. The rule is: view models never know whether data comes from a file, memory or a test."

---

## Slide 2 — One technical decision: a bug our own test caught

**On the slide**

Before (first version):

```swift
queue.async {
    try write(updated)
    entriesSubject.send(updated)          // send on the background queue
}
var entriesPublisher { entriesSubject.receive(on: DispatchQueue.main) }
```

→ The test `testValuesAreDeliveredOnTheMainThread` received **the same list twice**. A send on the background queue raced with a view model subscribing on main, and `CurrentValueSubject` delivered the value twice.

After:

```swift
queue.async {                             // file I/O stays off the main thread
    let result = self.applyAndSave(change)
    DispatchQueue.main.async {            // subjects touched only on main
        self.entriesSubject.send(newEntries)  // 1. the list
        promise(.success(()))                 // 2. then "saved"
    }
}
```

- **GCD:** a serial queue owns the file, so 50 saves in a row are never interleaved or lost.
- **Combine:** the subjects are touched only on main, so there is no race, and "list before saved" holds by construction.
- **Memory:** the repository and location provider have deallocation tests; view models use `[weak self]`; `assign(to:on: self)` is banned.

**Say:** "The fix made the code simpler and gave us an ordering guarantee for free. The test that found it now protects it."

*Backup point if asked:* Xcode 26 makes every type `@MainActor` by default, so the data layer is explicitly `nonisolated` (ADR 006). We learned that from a crash in HW4.

---

## Slide 3 — How I tested it

**On the slide**

| Area | Tests | What they prove |
| --- | --- | --- |
| File repository | 24 | add before load keeps old data, ordering, main-thread delivery, duplicate ids, corrupt, unreadable and newer-version files, write failure, 50 saves in a row |
| Model + errors | 9 | round trip keeps fractions of a second, encoding works off the main thread, no paths leaked in messages |
| In-memory + mock | 14 | the stand-ins behave like the real thing, so screens did not break at integration |
| Demo data, launch flags, app services | 21 | same seed → same data, 7-day streak even just after midnight, reset and seed order, one store per app |
| Weather | 23 | stubbed network (no real calls), fake location manager, timeout |
| Leak checking | 6 | the helper catches a real retain cycle; repositories, weather provider and a view controller are freed |
| App shell (UI) | 1 | the three tabs open |
| **Total** | **98** (97 unit + 1 UI) | **app coverage 96.6%**; unit tests repeated 150× with no failures after fixing one flaky test stub |

- Every test uses its own temporary folder, and none touch the real network.
- `-resetData`, `-seedDemoData` and `-disableWeather` give UI tests a known state.
- *(Screenshot: the coverage report from CI)*

**Say:** "The 50% requirement was easy because the data layer is plain Swift. The interesting part was testing the failure paths without permission tricks. For example, a write fails because the folder path is a file."

---

## Backup slide — Decisions on record

Seven ADRs in `docs/koalla05/adr/`, each with the alternatives we rejected:

1. MVVM over MVP/MVC
2. JSON file over Core Data/UserDefaults
3. GCD + Combine over actors
4. Repository API: load in `init`, eager actions
5. Model and project setup
6. Default MainActor isolation, `nonisolated` data layer
7. Weather design

An independent review of the plan found 13 issues before any code was written, including a data-loss bug ("save before load wipes the file").
