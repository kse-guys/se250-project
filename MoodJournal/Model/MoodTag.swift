import Foundation

/// What a mood entry is about. Stored in JSON as its raw `String`, so the file stays readable
/// and custom tags could be added later without a migration (ADR 005).
nonisolated enum MoodTag: String, CaseIterable, Codable, Sendable {
    case sleep
    case work
    case sport
    case friends
    case study
}

nonisolated extension MoodTag {
    var title: String { rawValue.capitalized }

    /// SF Symbol name. A plain `String`, so this file does not need UIKit.
    var symbolName: String {
        switch self {
        case .sleep: "bed.double"
        case .work: "briefcase"
        case .sport: "figure.run"
        case .friends: "person.2"
        case .study: "book"
        }
    }
}
