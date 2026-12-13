# Request: open "Mood & Weather" from Insights (from Member 2 to Member 4)

Date: 2026-12-13 · From: Olesia (Member 2) · To: Lena (Member 4, owner of Insights)

## What

Member 2 is building the **Mood & Weather** screen (the roadmap's stretch "Mood vs weather"). It shows the average mood for each weather type, one page per weather, with animated weather and a "mood by temperature" chart. We agreed it should **open from Insights**, because Insights is where patterns live, and that it should **not** be a separate tab.

## What we need on the Insights screen

1. A card or row titled **"Mood & Weather"** with a chevron, accessibility identifier `insights.moodWeather`.
2. Tapping it **pushes** the screen returned by an injected factory:
   ```swift
   typealias MoodWeatherFactory = () -> UIViewController
   // InsightsViewController(viewModel: …, makeMoodWeather: @escaping MoodWeatherFactory)
   navigationController?.pushViewController(makeMoodWeather(), animated: true)
   ```
   `SceneDelegate` builds the factory, the same way the entry form factory is passed to History.
3. Optional: show the card only when at least one entry has weather. Otherwise keep it and let the screen show its own empty state.

## What exists until Insights is built

Member 2's branch puts a **placeholder Insights screen** in the Insights tab. It has the same "Mood & Weather" card (`insights.moodWeather`) wired to the real factory, so the screen can be tested and demoed now. When you replace the placeholder with your Insights view controller, keep the card and the factory parameter. That is the only contract.

Placeholders for History and Settings are added the same way, so every tab and button leads somewhere while each member finishes their screen. Replace them freely.
