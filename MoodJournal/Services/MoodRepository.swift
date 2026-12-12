import Combine
import Foundation

/// Where mood entries are stored. The contract every screen codes against (ADR 004).
///
/// All callers are view models, which are MainActor, so the protocol says so explicitly.
/// `FileMoodRepository` is `nonisolated` and still satisfies it (ADR 006).
@MainActor
protocol MoodRepository: AnyObject {
    /// All entries, newest first (ties broken by `id`). Replays the latest value to new
    /// subscribers. Emits nothing until the store has been read, so screens never show a
    /// false "no entries" state. Values are delivered on the main queue.
    var entriesPublisher: AnyPublisher<[MoodEntry], Never> { get }

    /// The result of the initial read, emitted once and replayed to new subscribers.
    var loadOutcomePublisher: AnyPublisher<LoadOutcome, Never> { get }

    /// Each action starts its work immediately, even without a subscriber (eager).
    /// On success the new list is delivered on `entriesPublisher` *before* the action's value.
    func add(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError>
    func update(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError>
    func delete(id: MoodEntry.ID) -> AnyPublisher<Void, RepositoryError>
    func deleteAll() -> AnyPublisher<Void, RepositoryError>
}

nonisolated enum LoadOutcome: Equatable, Sendable {
    /// The store was read (or did not exist yet) and holds `count` entries.
    case loaded(count: Int)
    /// The file could not be decoded; it was moved to `backup` and the store starts empty.
    case recoveredFromCorruptFile(backup: URL)
    /// The file exists but could not be read; it is left untouched and writes are refused.
    case readFailed(String)
}

nonisolated enum RepositoryError: Error, Equatable, Sendable {
    case notFound(MoodEntry.ID)
    case readFailed(String)
    case writeFailed(String)
}

nonisolated extension RepositoryError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .notFound:
            "This entry no longer exists."
        case .readFailed:
            "Your journal could not be opened, so changes can't be saved right now."
        case .writeFailed:
            "The entry could not be saved. Please try again."
        }
    }
}
