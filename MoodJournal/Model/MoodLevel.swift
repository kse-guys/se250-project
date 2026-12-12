import Foundation

/// How the user feels, from 1 (awful) to 5 (great). Stored in JSON as its raw `Int`.
///
/// `nonisolated` because the repository encodes it on a background queue (ADR 006).
/// Colors are not here: they need UIKit and live in the View layer (ADR 005).
nonisolated enum MoodLevel: Int, CaseIterable, Codable, Sendable {
    case awful = 1
    case bad
    case okay
    case good
    case great
}

nonisolated extension MoodLevel {
    var emoji: String {
        switch self {
        case .awful: "😞"
        case .bad: "🙁"
        case .okay: "😐"
        case .good: "🙂"
        case .great: "😄"
        }
    }

    var title: String {
        switch self {
        case .awful: "Awful"
        case .bad: "Bad"
        case .okay: "Okay"
        case .good: "Good"
        case .great: "Great"
        }
    }
}
