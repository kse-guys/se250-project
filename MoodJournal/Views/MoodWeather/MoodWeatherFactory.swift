import UIKit

typealias MoodWeatherFactory = () -> UIViewController

/// Builds the Mood & Weather screen from the repository (called from the Insights placeholder).
enum MoodWeather {
    static func makeFactory(repository: MoodRepository, motion: MotionPreferences) -> MoodWeatherFactory {
        {
            MoodWeatherViewController(viewModel: MoodWeatherViewModel(repository: repository), motion: motion)
        }
    }
}
