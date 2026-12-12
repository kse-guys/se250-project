import Foundation

/// What `entries.json` contains: a schema version plus the entries (ADR 002).
///
/// Dates use `JSONEncoder`'s default strategy (a `Double`), which keeps fractions of a second;
/// `.iso8601` would drop them and an entry would no longer equal itself after a reload.
nonisolated struct StoredEntries: Codable, Equatable, Sendable {
    /// Bumped only for a breaking change. New optional fields do not need a bump.
    static let currentSchemaVersion = 1

    var schemaVersion: Int
    var entries: [MoodEntry]

    init(entries: [MoodEntry], schemaVersion: Int = StoredEntries.currentSchemaVersion) {
        self.schemaVersion = schemaVersion
        self.entries = entries
    }
}
