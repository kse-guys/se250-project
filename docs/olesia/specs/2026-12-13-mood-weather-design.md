# Mood & Weather screen and tab placeholders — design

Owner: Olesia (Member 2) · Date: 2026-12-13 · Status: **Approved by Olesia on 2026-12-13**
Depends on: [Log screen design](2026-12-13-log-screen-design.md) (`MoodBallView`, `MoodLevel+Color`, `SceneDelegate` wiring per ADR 009). Visual reference: Dribbble "Sunny Cloudy Rain" (Pinterest pin 1127166613027625647): a page per weather, a tinted background, a large weather illustration, a big number, a row of small weather icons, and a line chart card.

## 1. Intent

The roadmap's stretch item "Mood vs weather" shows mood by weather type. Member 1 already attaches `WeatherSnapshot` (one of 6 conditions plus °C) to new entries. Olesia took the screen on 2026-12-13. It should look like a weather app in the glossy Mood Jar style: one page per weather with an animated sky, the average mood as a big number and a mood ball, and a "mood by temperature" chart.

The same work also puts **placeholders** in every tab that is not built yet, so the app is navigable now and teammates replace their placeholder later:
- History: placeholder (Member 3);
- Insights: placeholder holding the real "Mood & Weather" card (Member 4);
- Settings: 4th tab placeholder (Member 4).

## 2. Goals, non-goals, anti-goals

**Goals**

1. A "Mood & Weather" screen pushed from a card on Insights (identifier `insights.moodWeather`), with:
   - 6 pages in fixed order **Clear, Cloudy, Rain, Snow, Fog, Storm**, swiped horizontally;
   - a background that blends smoothly between page colours while swiping;
   - each page: a large glossy weather icon, an animated sky, the average mood (one decimal), a `MoodBallView` of the rounded mood, and "N entries";
   - a bottom selector row of the 6 conditions with small mood balls, kept in sync with the page, where tapping one scrolls to it;
   - a "Mood by temperature" chart card, custom-drawn;
   - a headline "You feel best on clear days" for the condition with the highest average among those with ≥ 3 entries, hidden when none qualifies.
2. Placeholders: a History placeholder, an Insights placeholder with the working card, and a Settings tab placeholder.
3. The same quality rules as the Log screen: MVVM, one `State`, injection, tests, accessibility, Reduce Motion, the leak check.

**Non-goals:** the Insights, History and Settings screens themselves; fetching weather (Member 1 already does it); weather for old entries; a location UI.

**Anti-goals:**
- a weather page that looks broken when it has no data;
- animations running with Reduce Motion on;
- UIKit in the view model or the calculator.

## 3. Approaches considered (UI for the pages)

| | Approach | Trade-off | Verdict |
| --- | --- | --- | --- |
| **1** | **`UICollectionView`, horizontal paging, one full-page cell per condition; `scrollViewDidScroll` drives the background blend and the selector** | Smooth colour blend like the reference; a bit more sync code | **Chosen by Olesia** |
| 2 | `UIPageViewController` | Least code, but no continuous scroll offset, so the colour jumps after the swipe | Rejected |
| 3 | One page, switched only by the bottom selector | Simplest; loses the swipe that defines the reference | Rejected |

Placement, chosen by Olesia: a card on Insights pushes the screen, through a factory injected into Insights. Rejected alternatives: a 5th tab (HIG maximum, and it promotes a stretch feature to a main section) and a section inside Insights (no room for paging).

## 4. Design

### 4.1 Data

`MoodWeatherCalculator` is pure and lives in `ViewModels/MoodWeather/`, using Foundation only:

- `summaries(_ entries: [MoodEntry]) -> [WeatherSummary]` returns **all 6** conditions in the fixed order. Each `WeatherSummary` has:
  - `condition`;
  - `count`;
  - `averageMood: Double?`, nil when count is 0;
  - `roundedMood: MoodLevel?`, rounded half up.

  Entries without weather are ignored.
- `temperatureCurve(_ entries:) -> [TemperaturePoint]` buckets temperatures into **2 °C** bins (`floor(t/2)*2`). Each point is `(bucketStart: Double, averageMood: Double, count: Int)`. Only bins with entries are included, sorted ascending.
- `bestCondition(_ summaries:) -> WeatherSnapshot.Condition?` is the highest average with `count >= 3`. Ties break by the fixed order.

All entries are used, not only today's.

### 4.2 View model

```swift
struct MoodWeatherState: Equatable {
    var pages: [WeatherSummary]        // always 6
    var selectedIndex: Int
    var curve: [TemperaturePoint]
    var headline: String?              // "You feel best on clear days" or nil
    var isEmpty: Bool                  // no entry has weather
    var isLoading: Bool
}
final class MoodWeatherViewModel {
    @Published private(set) var state: MoodWeatherState
    init(repository: MoodRepository)
    func select(index: Int)
}
```

The view model subscribes to `entriesPublisher` with `[weak self]` and no `receive(on:)`.

### 4.3 Screen

```
nav: "Mood & Weather" (pushed, standard back)
headline (if any)
┌ page (collection view cell, full width) ───────────┐
│  [animated sky: CAEmitterLayer]                    │
│  large glossy SF Symbol                            │
│  MoodBallView(.large) of roundedMood               │
│  4.2            "Clear · 18 entries"               │
│  empty page: dimmed icon, no ball, "No clear days logged yet" │
└────────────────────────────────────────────────────┘
selector row: 6 × (small symbol + small ball or grey dot)   moodWeather.selector.<condition>
card "Mood by temperature": custom line chart (CAShapeLayer)   moodWeather.chart
```

- **Background.** Each condition has a light and dark background colour:
  - Clear: sky blue;
  - Cloudy: soft grey-blue;
  - Rain: deeper blue;
  - Snow: icy white-blue;
  - Fog: pale grey;
  - Storm: dark violet, with light text.

  While scrolling, `progress = contentOffset.x / pageWidth` blends the two neighbouring colours linearly. The blend is a pure function `blend(_ a: RGBA, _ b: RGBA, t: CGFloat)` so it can be tested.
- **Icons.** SF Symbols `sun.max.fill`, `cloud.fill`, `cloud.rain.fill`, `snowflake`, `cloud.fog.fill`, `cloud.bolt.rain.fill`, about 120 pt. The symbol image masks a radial `CAGradientLayer` (white highlight top-left), the same glossy treatment as the balls.
- **Sky animation** (`WeatherSkyView`, one per page):
  - Rain: falling drops (`CAEmitterLayer`, line emitter at the top);
  - Snow: slow flakes with sway;
  - Storm: rain plus a flash (a white overlay opacity keyframe every 3–5 s);
  - Fog: 2–3 large, very transparent particles drifting slowly;
  - Clear: sun rays rotating slowly;
  - Cloudy: one soft cloud symbol drifting.

  Only the **visible** page animates. Off-screen pages set `birthRate = 0`. With Reduce Motion, nothing animates and pages are static.
- **Chart.** `TemperatureChartView`:
  - x axis: temperature bins, labelled "−6°", "0°", "+4°";
  - y axis: mood 1–5, with the mood balls as tiny markers at 1 and 5;
  - a smooth line through the points, each dot coloured by its rounded mood;
  - with fewer than 2 points it shows "Not enough data yet";
  - VoiceOver: one element summarising "Your mood is highest around 2 °C".
- **Whole-screen empty state** (`isEmpty`): pages are hidden. The message reads "Mood & Weather fills in as you log moods. Weather is added automatically when location access is allowed." (`moodWeather.empty`).
- **Accessibility:**
  - each page is one element: "Clear. Average mood 4.2, Good. 18 entries.";
  - selector buttons are labelled with the condition and have the `.selected` trait;
  - `moodWeather.page.<condition>`.

### 4.4 Placeholders and wiring

- `InsightsPlaceholderViewController(makeMoodWeather:)` shows the title "Insights" with "Coming soon" text, and **one real card** "Mood & Weather ›" (`insights.moodWeather`) that pushes `makeMoodWeather()`.
- History and Settings reuse Member 1's `PlaceholderViewController(title:)`. Settings is a 4th tab: SF Symbol `gearshape`, id `nav.settings`.
- `SceneDelegate` builds `makeMoodWeather` from `services.repository` and passes it to the Insights placeholder.
- The teammate contract is in [`../requests/2026-12-13-insights-weather-entry.md`](../requests/2026-12-13-insights-weather-entry.md).

## 5. Tests

| Kind | Target | Behaviours |
| --- | --- | --- |
| Unit | `MoodWeatherCalculator` | 6 conditions always, in order; entries without weather ignored; averages; half-up rounding; temperature bins (−5.9 → −6, −0.1 → −2, 1.9 → 0); best condition needs count ≥ 3; ties use the fixed order; empty input |
| Unit | `blend` | t = 0 gives a, t = 1 gives b, t = 0.5 gives the midpoint; t is clamped |
| Unit | `MoodWeatherViewModel` | loading → ready; isEmpty when no weather; headline text; select index; updates when the repository emits; deallocation |
| View | `MoodWeatherViewController` | 6 pages; the selector follows a programmatic scroll; tapping the selector scrolls; empty state; identifiers; the Reduce Motion path sets emitter birth rates to 0; deallocation |
| View | `TemperatureChartView` | "Not enough data" with < 2 points; one dot per point |
| View | `InsightsPlaceholderViewController` | the card pushes the factory's view controller |
| UI | app | 4 tabs exist; Insights → Mood & Weather opens; after `-resetData` the empty state is shown |

## 6. Left to the builder

Exact colours (with contrast ≥ 4.5:1 for text on each background), emitter parameters, chart curve smoothing, cell layout constants, the selector's look.

## 7. Team

- **Lena:** keep the card and the factory when replacing the Insights placeholder (request file). The Settings tab placeholder is hers to replace.
- **Vika:** the History placeholder is hers to replace. She receives `makeEntryForm` (Log ADR 009).
- **Alla:** demo data with weather (separate request); without it, the screen shows the empty state in the demo.

## 8. Builder's calls after review (the reviewer found nothing that blocks planning)

- **Initial page:** the best condition if there is one. Otherwise the first condition that has entries. Otherwise Clear.
- **Headline adjectives:** clear → "clear", cloudy → "cloudy", rain → "rainy", snow → "snowy", fog → "foggy", storm → "stormy". The pattern is "You feel best on <adjective> days".
- **Loading:** a centred activity indicator. No pages are shown and no empty state.
- **Tab bar:** stays visible on the pushed screen (standard navigation push).
- The chart and the headline use all entries, not the selected page.
- **Order of work:** after the Log plan's Task 10, because both edit `makeTabBarController`.
