import Foundation

/// One logged mood. A user may log several per day (ADR 005).
///
/// `date` is an absolute moment in time; "which day" is always worked out with a `Calendar`.
/// Diffable data sources should use `id` as the item identifier, so editing an entry reloads
/// its cell instead of replacing it.
nonisolated struct MoodEntry: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var date: Date
    var mood: MoodLevel
    var tags: Set<MoodTag>
    var note: String
    var weather: WeatherSnapshot?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        mood: MoodLevel,
        tags: Set<MoodTag> = [],
        note: String = "",
        weather: WeatherSnapshot? = nil
    ) {
        self.id = id
        self.date = date
        self.mood = mood
        self.tags = tags
        self.note = note
        self.weather = weather
    }
}

nonisolated extension MoodEntry {
    /// The app-wide order: newest first, ties broken by `id` so the order is always stable.
    static func isOrderedBefore(_ lhs: MoodEntry, _ rhs: MoodEntry) -> Bool {
        if lhs.date != rhs.date { return lhs.date > rhs.date }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}

nonisolated extension Array where Element == MoodEntry {
    /// Entries in the app-wide order (see `MoodEntry.isOrderedBefore`).
    func sortedNewestFirst() -> [MoodEntry] {
        sorted(by: MoodEntry.isOrderedBefore)
    }
}
