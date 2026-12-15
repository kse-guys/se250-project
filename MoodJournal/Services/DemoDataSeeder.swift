import Foundation

/// Builds about 45 days of believable demo entries for the presentation and UI tests (ADR 005).
///
/// Deterministic: the same `now`, `calendar` and `seed` always give the same entries, with
/// fixed ids (`D0000000-0000-0000-0000-000000000001` is the newest). Dates are relative to
/// `now`, so the demo never goes stale. The last 7 days always have entries, so the streak
/// shows on presentation day. Tags push the mood up or down, so Insights has patterns to find.
nonisolated enum DemoDataSeeder {
    static let dayCount = 45
    static let guaranteedStreakDays = 7
    static let defaultSeed: UInt64 = 2026

    static func makeEntries(
        now: Date = Date(),
        calendar: Calendar = .current,
        seed: UInt64 = defaultSeed
    ) -> [MoodEntry] {
        var generator = SeededGenerator(seed: seed)
        let today = calendar.startOfDay(for: now)
        var drafts: [(date: Date, mood: MoodLevel, tags: Set<MoodTag>, note: String)] = []

        for dayOffset in 0..<dayCount {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let mustLog = dayOffset < guaranteedStreakDays
            if !mustLog && Int.random(in: 0..<10, using: &generator) == 0 { continue } // ~10% days skipped

            let entriesToday = Int.random(in: 1...2, using: &generator)
            for _ in 0..<entriesToday {
                let minutes = Int.random(in: (8 * 60)...(21 * 60), using: &generator)
                guard var date = calendar.date(byAdding: .minute, value: minutes, to: day) else { continue }
                if date > now {
                    // Later today than "now": move it into the past, but never before midnight,
                    // so today keeps its entry and the streak holds even at 00:30.
                    let earlier = now.addingTimeInterval(-Double(Int.random(in: 1...120, using: &generator)) * 60)
                    date = max(earlier, today)
                }
                let isWeekend = calendar.isDateInWeekend(day)
                let tags = randomTags(isWeekend: isWeekend, using: &generator)
                let mood = mood(for: tags, isWeekend: isWeekend, using: &generator)
                let note = Int.random(in: 0..<3, using: &generator) == 0 ? notes.randomElement(using: &generator)! : ""
                drafts.append((date, mood, tags, note))
            }
        }

        let sorted = drafts.sorted { $0.date > $1.date }
        return sorted.enumerated().map { index, draft in
            MoodEntry(id: demoID(index + 1), date: draft.date, mood: draft.mood, tags: draft.tags, note: draft.note)
        }
    }

    /// Fixed id of the `number`-th newest demo entry, starting at 1.
    static func demoID(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "D0000000-0000-0000-0000-%012d", number))!
    }

    // MARK: - Private

    private static let notes = [
        "Slept well for once",
        "Long day at work",
        "Morning run felt great",
        "Coffee with friends",
        "Exam prep all evening",
        "Quiet day at home"
    ]

    /// The seeder's tag pattern: work and study on weekdays, sport and friends at weekends.
    /// Internal so `PresentationDemoData` gives today's entries the same kind of tags.
    static func randomTags(isWeekend: Bool, using generator: inout SeededGenerator) -> Set<MoodTag> {
        var tags: Set<MoodTag> = []
        let pool: [MoodTag] = isWeekend ? [.sleep, .sport, .friends, .friends] : [.work, .work, .study, .sleep, .sport]
        for _ in 0..<Int.random(in: 1...2, using: &generator) {
            tags.insert(pool.randomElement(using: &generator)!)
        }
        return tags
    }

    private static func mood(for tags: Set<MoodTag>, isWeekend: Bool, using generator: inout SeededGenerator) -> MoodLevel {
        var score = 3 + Int.random(in: -1...1, using: &generator)
        if tags.contains(.sport) { score += 1 }
        if tags.contains(.friends) { score += 1 }
        if tags.contains(.work) { score -= 1 }
        if tags.contains(.study) && !isWeekend { score -= 1 }
        return MoodLevel(rawValue: min(max(score, 1), 5))!
    }
}

/// SplitMix64: a tiny, fast generator that gives the same sequence for the same seed,
/// unlike `SystemRandomNumberGenerator`.
nonisolated struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
