import Foundation

/// The data set for the live demo and the backup video (request from Olesia, 2026-12-13).
///
/// It wraps `DemoDataSeeder` without changing it:
/// - **Earlier days** are the seeder's entries, with the same moods, tags, notes and dates.
/// - **Today** has exactly 5 entries (Good, Okay, Great, Bad, Good, oldest first), so the jar is full
///   on stage. They are spread evenly between midnight and `now`, so none is ever in the future.
/// - **Every entry has weather**, leaning on its mood, so Mood & Weather shows a pattern:
///   good moods are mostly clear, okay is mostly cloudy, bad moods are mostly rain or cloud.
///   Temperatures are a Kyiv December, −6 to +4 °C.
///
/// Deterministic: the same `now`, `calendar` and `seed` always give the same entries.
nonisolated enum PresentationDemoData {
    static let todayMoods: [MoodLevel] = [.good, .okay, .great, .bad, .good]
    static let temperatureRange: ClosedRange<Double> = -6...4

    static func makeEntries(
        now: Date = Date(),
        calendar: Calendar = .current,
        seed: UInt64 = DemoDataSeeder.defaultSeed
    ) -> [MoodEntry] {
        let earlier = DemoDataSeeder.makeEntries(now: now, calendar: calendar, seed: seed)
            .filter { !calendar.isDate($0.date, inSameDayAs: now) }
        let today = todayEntries(now: now, calendar: calendar, seed: seed)

        // A separate generator for weather, so adding weather never shifts the seeder's moods.
        var weatherGenerator = SeededGenerator(seed: seed &+ 0x5EA7_4E52)
        return (today + earlier)
            .sortedNewestFirst()
            .map { entry in
                var entry = entry
                entry.weather = weather(for: entry.mood, using: &weatherGenerator)
                return entry
            }
    }

    /// Fixed id of today's `number`-th entry, 1 being the oldest.
    static func todayID(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "E0000000-0000-0000-0000-%012d", number))!
    }

    // MARK: - Private

    private static func todayEntries(now: Date, calendar: Calendar, seed: UInt64) -> [MoodEntry] {
        var generator = SeededGenerator(seed: seed &+ 0x70DA_7000)
        let start = calendar.startOfDay(for: now)
        let isWeekend = calendar.isDateInWeekend(now)
        let slots = Double(todayMoods.count + 1)
        let step = now.timeIntervalSince(start) / slots

        return todayMoods.enumerated().map { index, mood in
            let k = Double(index + 1)
            // Evenly spread from midnight to now. In the first seconds after midnight the spread is
            // under a second, so entries sit 1 s apart ending at `now` instead: never in the future,
            // though at 00:00:0x the oldest may land just before midnight.
            let date = step >= 1
                ? start.addingTimeInterval(k * step)
                : now.addingTimeInterval(-Double(todayMoods.count - index - 1))
            return MoodEntry(
                id: todayID(index + 1),
                date: date,
                mood: mood,
                tags: DemoDataSeeder.randomTags(isWeekend: isWeekend, using: &generator)
            )
        }
    }

    private static func weather(for mood: MoodLevel, using generator: inout SeededGenerator) -> WeatherSnapshot {
        let weights: [(WeatherSnapshot.Condition, Int)]
        switch mood {
        case .great, .good:
            weights = [(.clear, 60), (.cloudy, 25), (.snow, 10), (.fog, 5)]
        case .okay:
            weights = [(.cloudy, 55), (.clear, 20), (.fog, 10), (.snow, 10), (.rain, 5)]
        case .bad, .awful:
            weights = [(.rain, 45), (.cloudy, 35), (.fog, 10), (.snow, 5), (.storm, 5)]
        }
        var roll = Int.random(in: 0..<weights.reduce(0) { $0 + $1.1 }, using: &generator)
        var condition = weights[0].0
        for (candidate, weight) in weights {
            if roll < weight { condition = candidate; break }
            roll -= weight
        }
        // Tenths of a degree, so the value is exactly rounded to 0.1.
        let tenths = Int.random(in: Int(temperatureRange.lowerBound * 10)...Int(temperatureRange.upperBound * 10),
                                using: &generator)
        return WeatherSnapshot(condition: condition, temperatureC: Double(tenths) / 10)
    }
}
