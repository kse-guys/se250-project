import Foundation

nonisolated struct DailyMoodPoint: Equatable, Sendable {
    let day: Date
    let averageMood: Double?
}

nonisolated struct RankedMoodTag: Equatable, Sendable {
    let tag: MoodTag
    let averageMood: Double
    let place: Int
}

nonisolated struct MoodInsights: Equatable, Sendable {
    let weeklyAverage: Double?
    let monthlyAverage: Double?
    /// Seven local calendar days, oldest first. Missing days have a nil average.
    let weeklyChart: [DailyMoodPoint]
    let rankedTags: [RankedMoodTag]
    let currentStreak: Int
}

nonisolated enum InsightsCalculator {
    static func calculate(_ entries: [MoodEntry], asOf date: Date, calendar: Calendar) -> MoodInsights {
        let today = calendar.startOfDay(for: date)
        let entriesByDay = Dictionary(grouping: entries.filter { $0.date <= date }) {
            calendar.startOfDay(for: $0.date)
        }

        var month: [DailyMoodPoint] = []
        var moodsByTag: [MoodTag: [Double]] = [:]
        for offset in -29...0 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let start = calendar.startOfDay(for: day)
            let dayEntries = entriesByDay[start] ?? []
            let moods = dayEntries.map { Double($0.mood.rawValue) }
            month.append(DailyMoodPoint(day: start, averageMood: mean(moods)))
            for entry in dayEntries {
                for tag in entry.tags {
                    moodsByTag[tag, default: []].append(Double(entry.mood.rawValue))
                }
            }
        }

        let week = Array(month.suffix(7))
        return MoodInsights(
            weeklyAverage: mean(week.compactMap(\.averageMood)),
            monthlyAverage: mean(month.compactMap(\.averageMood)),
            weeklyChart: week,
            rankedTags: rankTags(moodsByTag),
            currentStreak: streak(in: entriesByDay, today: today, calendar: calendar)
        )
    }

    private static func rankTags(_ moodsByTag: [MoodTag: [Double]]) -> [RankedMoodTag] {
        // Stable sort keeps model order for ties.
        let averages = MoodTag.allCases.compactMap { tag -> (tag: MoodTag, average: Double)? in
            guard let values = moodsByTag[tag], let average = mean(values) else { return nil }
            return (tag, average)
        }.sorted { $0.average > $1.average }

        var ranking: [RankedMoodTag] = []
        for (index, result) in averages.enumerated() {
            var place = index + 1
            if let previous = ranking.last, previous.averageMood == result.average {
                place = previous.place
            }
            ranking.append(RankedMoodTag(tag: result.tag, averageMood: result.average, place: place))
        }
        return ranking
    }

    private static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private static func streak(in entriesByDay: [Date: [MoodEntry]], today: Date, calendar: Calendar) -> Int {
        var day = today
        // Today is still open. Yesterday can anchor the streak until the first log today.
        var count = entriesByDay[today] == nil ? 0 : 1
        while let previous = calendar.date(byAdding: .day, value: -1, to: day) {
            day = calendar.startOfDay(for: previous)
            guard entriesByDay[day] != nil else { break }
            count += 1
        }
        return count
    }
}
