import Combine
import Foundation

/// A `MoodRepository` without a disk, for building screens before `FileMoodRepository`
/// is wired in. It is the roadmap's kickoff "mock" (ADR 004).
///
/// It copies the file repository's timing on purpose: results arrive on a later main-queue
/// turn, the new list before the action's success. Screens built against it therefore keep
/// working when the real repository is swapped in.
final class InMemoryMoodRepository: MoodRepository {
    private var entries: [MoodEntry]
    private let entriesSubject = CurrentValueSubject<[MoodEntry]?, Never>(nil)
    private let loadOutcomeSubject = CurrentValueSubject<LoadOutcome?, Never>(nil)

    init(entries: [MoodEntry] = []) {
        let sorted = entries.sortedNewestFirst()
        self.entries = sorted
        DispatchQueue.main.async { [entriesSubject, loadOutcomeSubject] in
            loadOutcomeSubject.send(.loaded(count: sorted.count))
            entriesSubject.send(sorted)
        }
    }

    deinit { Lifecycle.logDeinit(self) }

    var entriesPublisher: AnyPublisher<[MoodEntry], Never> {
        entriesSubject.compactMap { $0 }.eraseToAnyPublisher()
    }

    var loadOutcomePublisher: AnyPublisher<LoadOutcome, Never> {
        loadOutcomeSubject.compactMap { $0 }.eraseToAnyPublisher()
    }

    /// Same rule as the file repository: a repeated id is ignored and still succeeds.
    func add(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError> {
        apply { entries in
            guard !entries.contains(where: { $0.id == entry.id }) else { return }
            entries.append(entry)
        }
    }

    func update(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError> {
        apply { entries in
            guard let index = entries.firstIndex(where: { $0.id == entry.id }) else {
                throw RepositoryError.notFound(entry.id)
            }
            entries[index] = entry
        }
    }

    func delete(id: MoodEntry.ID) -> AnyPublisher<Void, RepositoryError> {
        apply { entries in
            guard let index = entries.firstIndex(where: { $0.id == id }) else {
                throw RepositoryError.notFound(id)
            }
            entries.remove(at: index)
        }
    }

    func deleteAll() -> AnyPublisher<Void, RepositoryError> {
        replaceAll(with: [])
    }

    func replaceAll(with replacement: [MoodEntry]) -> AnyPublisher<Void, RepositoryError> {
        apply { entries in
            entries = try replacement.validatedJournalReplacement()
        }
    }

    /// Applies `change` to a copy, keeps it only if it does not throw, then delivers the new
    /// list and the result on the next main-queue turn (list first).
    private func apply(_ change: (inout [MoodEntry]) throws -> Void) -> AnyPublisher<Void, RepositoryError> {
        var updated = entries
        let result: Result<[MoodEntry], RepositoryError>
        do {
            try change(&updated)
            result = .success(updated.sortedNewestFirst())
        } catch let error as RepositoryError {
            result = .failure(error)
        } catch {
            result = .failure(.writeFailed(error.localizedDescription))
        }
        if case .success(let newEntries) = result {
            entries = newEntries
        }

        // Future runs its closure immediately: the change above has already happened,
        // and the result is stored for a subscriber that arrives later.
        return Future { [entriesSubject] promise in
            DispatchQueue.main.async {
                switch result {
                case .success(let newEntries):
                    entriesSubject.send(newEntries)
                    promise(.success(()))
                case .failure(let error):
                    promise(.failure(error))
                }
            }
        }
        .eraseToAnyPublisher()
    }
}
