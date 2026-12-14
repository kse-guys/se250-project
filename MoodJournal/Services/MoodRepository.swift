import Combine
import Foundation

/// Where mood entries are stored. The contract every screen codes against (ADR 004).
///
/// All callers are view models, which are MainActor, so the protocol says so explicitly.
/// `FileMoodRepository` is `nonisolated` and still satisfies it (ADR 006).
@MainActor
protocol MoodRepository: AnyObject {
    /// All entries, newest first (ties broken by `id`). Replays the latest value to new
    /// subscribers. Emits nothing until the store has been read. Values are delivered on
    /// the main queue.
    ///
    /// After a read failure it emits `[]`, but the journal is not really empty: a screen's
    /// empty state must check `loadOutcomePublisher` for `.readFailed` and show an error instead.
    var entriesPublisher: AnyPublisher<[MoodEntry], Never> { get }

    /// The result of the initial read, emitted once and replayed to new subscribers.
    var loadOutcomePublisher: AnyPublisher<LoadOutcome, Never> { get }

    /// Each action starts its work immediately, even without a subscriber (eager).
    /// On success the new list is delivered on `entriesPublisher` *before* the action's value.
    /// `add` with an id that is already stored changes nothing and succeeds (idempotent).
    func add(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError>
    func update(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError>
    func delete(id: MoodEntry.ID) -> AnyPublisher<Void, RepositoryError>
    func deleteAll() -> AnyPublisher<Void, RepositoryError>
    /// Replaces the entire journal in one write. A failed replacement preserves the old journal.
    func replaceAll(with entries: [MoodEntry]) -> AnyPublisher<Void, RepositoryError>
}

nonisolated extension Array where Element == MoodEntry {
    func validatedJournalReplacement() throws -> [MoodEntry] {
        guard Set(map(\.id)).count == count else {
            throw RepositoryError.writeFailed("Duplicate entry identifiers in replacement")
        }
        return self
    }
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
