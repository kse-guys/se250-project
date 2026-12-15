import Foundation

nonisolated struct WeatherSummary: Equatable, Sendable {
    let condition: WeatherSnapshot.Condition
    let count: Int
    let averageMood: Double?
    let roundedMood: MoodLevel?
}

nonisolated struct TemperaturePoint: Equatable, Sendable {
    let bucketStart: Double
    let averageMood: Double
    let count: Int
}

/// Pure statistics for the Mood & Weather screen. Entries without weather are ignored.
nonisolated enum MoodWeatherCalculator {
    static let order: [WeatherSnapshot.Condition] = [.clear, .cloudy, .rain, .snow, .fog, .storm]

    /// Minimum entries a condition needs to be called "best".
    private static let minimumEntriesForBest = 3
    private static let binWidth = 2.0

    static func summaries(_ entries: [MoodEntry]) -> [WeatherSummary] {
        order.map { condition in
            let moods = entries
                .filter { $0.weather?.condition == condition }
                .map { Double($0.mood.rawValue) }
            guard !moods.isEmpty else {
                return WeatherSummary(condition: condition, count: 0, averageMood: nil, roundedMood: nil)
            }
            let average = moods.reduce(0, +) / Double(moods.count)
            // Half up: 3.5 -> 4, 2.5 -> 3 (`.rounded()` defaults to toNearestOrAwayFromZero).
            let rounded = MoodLevel(rawValue: Int(average.rounded(.toNearestOrAwayFromZero)))
            return WeatherSummary(condition: condition, count: moods.count, averageMood: average, roundedMood: rounded)
        }
    }

    static func temperatureCurve(_ entries: [MoodEntry]) -> [TemperaturePoint] {
        var bins: [Double: [Double]] = [:]
        for entry in entries {
            guard let weather = entry.weather else { continue }
            let start = (weather.temperatureC / binWidth).rounded(.down) * binWidth
            bins[start, default: []].append(Double(entry.mood.rawValue))
        }
        return bins.keys.sorted().map { start in
            let moods = bins[start] ?? []
            return TemperaturePoint(
                bucketStart: start,
                averageMood: moods.reduce(0, +) / Double(moods.count),
                count: moods.count
            )
        }
    }

    /// Highest average among conditions with enough entries. Ties go to the earlier in `order`.
    static func bestCondition(_ summaries: [WeatherSummary]) -> WeatherSnapshot.Condition? {
        var best: (condition: WeatherSnapshot.Condition, average: Double)?
        for condition in order {
            guard let summary = summaries.first(where: { $0.condition == condition }),
                  summary.count >= minimumEntriesForBest,
                  let average = summary.averageMood else { continue }
            if best == nil || average > best!.average {
                best = (condition, average)
            }
        }
        return best?.condition
    }

    static func adjective(_ condition: WeatherSnapshot.Condition) -> String {
        switch condition {
        case .clear: "clear"
        case .cloudy: "cloudy"
        case .rain: "rainy"
        case .snow: "snowy"
        case .fog: "foggy"
        case .storm: "stormy"
        }
    }
}
