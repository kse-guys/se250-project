# Coverage — Member 2 files

Measured on 2026-12-13 on the working tree of `olesia/log-screen` (uncommitted), simulator iPhone 17 Pro, Xcode 26.5.

## Command

Run from the repo root:

```sh
rm -rf /tmp/log.xcresult
xcodebuild test -project MoodJournal.xcodeproj -scheme MoodJournal \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -enableCodeCoverage YES -parallel-testing-enabled NO \
  -resultBundlePath /tmp/log.xcresult
xcrun xccov view --report --files-for-target MoodJournal.app /tmp/log.xcresult
```

Result: `** TEST SUCCEEDED **`. 307 unit tests and 9 UI tests (316 total), 0 failures.

The percentages below were measured before the final fix wave (final whole-branch review). After it the suite is **314 unit tests and 9 UI tests (323 total), 0 failures**; coverage was not re-measured.

The run includes the UI tests, so lines exercised only by the app running (for example `SceneDelegate`) count as covered. Member 2 files are everything under `MoodJournal/ViewModels/`, `MoodJournal/Views/{Components,Today,EntryForm,MoodWeather,Placeholders}/`, `MoodJournal/Services/Feedback/`, plus `SceneDelegate.swift`.

## Totals

| Scope | Covered / executable lines | Coverage |
| --- | --- | --- |
| Member 2 files | 3190 / 3275 | **97.4 %** |
| Whole `MoodJournal.app` target | 3850 / 3958 | **97.3 %** |

Both targets are met by a wide margin: every view model is at or above 93 %, every view at or above 89 %. No test was added to raise a number. Files with no executable lines (`EntryFormMode.swift`, `MoodContainerView.swift`, which hold only an enum and a protocol) do not appear in the report.

The lowest file is `TiltProviding.swift` at 45.7 %. The uncovered part is the live `CMMotionManager` handler, which the simulator cannot feed with motion. The tests cover the protocol, the fake and the no-op provider.

### View models (target ≥ 90 %)

| File | Covered / executable lines | Coverage |
| --- | --- | --- |
| `MoodJournal/ViewModels/EntryForm/LogMoodViewModel.swift` | 154 / 154 | 100.0 % |
| `MoodJournal/ViewModels/MoodWeather/ColorBlend.swift` | 6 / 6 | 100.0 % |
| `MoodJournal/ViewModels/MoodWeather/MoodWeatherCalculator.swift` | 79 / 80 | 98.8 % |
| `MoodJournal/ViewModels/MoodWeather/MoodWeatherViewModel.swift` | 46 / 46 | 100.0 % |
| `MoodJournal/ViewModels/Today/JarDiff.swift` | 23 / 24 | 95.8 % |
| `MoodJournal/ViewModels/Today/JarModels.swift` | 57 / 61 | 93.4 % |
| `MoodJournal/ViewModels/Today/TodayViewModel.swift` | 79 / 79 | 100.0 % |
| **Total** | **444 / 450** | **98.7 %** |

### Views (target ≥ 60 %)

| File | Covered / executable lines | Coverage |
| --- | --- | --- |
| `MoodJournal/Views/Components/MoodBallView.swift` | 142 / 142 | 100.0 % |
| `MoodJournal/Views/Components/MoodLevel+Color.swift` | 19 / 19 | 100.0 % |
| `MoodJournal/Views/Components/MoodPickerView.swift` | 145 / 148 | 98.0 % |
| `MoodJournal/Views/Components/TagChipsView.swift` | 119 / 122 | 97.5 % |
| `MoodJournal/Views/Components/Theme.swift` | 14 / 14 | 100.0 % |
| `MoodJournal/Views/EntryForm/EntryFormFactory.swift` | 29 / 29 | 100.0 % |
| `MoodJournal/Views/EntryForm/EntryFormViewController.swift` | 266 / 268 | 99.3 % |
| `MoodJournal/Views/MoodWeather/GlossySymbolView.swift` | 42 / 47 | 89.4 % |
| `MoodJournal/Views/MoodWeather/MoodWeatherFactory.swift` | 8 / 8 | 100.0 % |
| `MoodJournal/Views/MoodWeather/MoodWeatherViewController.swift` | 267 / 271 | 98.5 % |
| `MoodJournal/Views/MoodWeather/TemperatureChartView.swift` | 182 / 185 | 98.4 % |
| `MoodJournal/Views/MoodWeather/WeatherPageCell.swift` | 80 / 82 | 97.6 % |
| `MoodJournal/Views/MoodWeather/WeatherSelectorView.swift` | 82 / 83 | 98.8 % |
| `MoodJournal/Views/MoodWeather/WeatherSkyView.swift` | 221 / 222 | 99.5 % |
| `MoodJournal/Views/MoodWeather/WeatherStyle.swift` | 41 / 41 | 100.0 % |
| `MoodJournal/Views/Placeholders/InsightsPlaceholderViewController.swift` | 63 / 63 | 100.0 % |
| `MoodJournal/Views/Today/JarGeometry.swift` | 110 / 111 | 99.1 % |
| `MoodJournal/Views/Today/JarView.swift` | 453 / 463 | 97.8 % |
| `MoodJournal/Views/Today/LatestEntryCardView.swift` | 127 / 142 | 89.4 % |
| `MoodJournal/Views/Today/TodayViewController.swift` | 198 / 200 | 99.0 % |
| **Total** | **2608 / 2660** | **98.0 %** |

### Feedback services and app wiring (no target)

| File | Covered / executable lines | Coverage |
| --- | --- | --- |
| `MoodJournal/App/SceneDelegate.swift` | 87 / 88 | 98.9 % |
| `MoodJournal/Services/Feedback/HapticsPlaying.swift` | 22 / 22 | 100.0 % |
| `MoodJournal/Services/Feedback/MotionPreferences.swift` | 8 / 9 | 88.9 % |
| `MoodJournal/Services/Feedback/TiltProviding.swift` | 21 / 46 | 45.7 % |
| **Total** | **138 / 165** | **83.6 %** |
