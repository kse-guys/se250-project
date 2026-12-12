import Foundation

/// The day's weather when an entry was logged. Only filled in if the weather stretch goal
/// is built; entries without it decode fine because `MoodEntry.weather` is optional (ADR 005).
nonisolated struct WeatherSnapshot: Codable, Hashable, Sendable {
    nonisolated enum Condition: String, CaseIterable, Codable, Sendable {
        case clear, cloudy, fog, rain, snow, storm
    }

    var condition: Condition
    var temperatureC: Double
}
