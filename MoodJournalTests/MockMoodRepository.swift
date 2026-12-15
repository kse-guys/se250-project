import Combine
import Foundation
@testable import MoodJournal

/// Test double for view model tests (ADR 004). Synchronous on purpose, so view model tests
/// stay short: it records every call and answers with `nextResult`.
///
/// Members 2–4: push data with `send(_:)`, make an action fail with
/// `nextResult = .failure(.writeFailed("disk full"))`, and check `added` / `updated` / `deletedIDs`.
/// To test the "still loading" state, create it with `emitsImmediately: false`: like the real
/// repository before its file is read, it publishes nothing until you call `finishLoading()`.
@MainActor
final class MockMoodRepository: MoodRepository {
    // `nil` means "still loading" and is filtered out, as in `FileMoodRepository`.
    private let entriesSubject = CurrentValueSubject<[MoodEntry]?, Never>(nil)
    private let loadOutcomeSubject = CurrentValueSubject<LoadOutcome?, Never>(nil)
    private let initialEntries: [MoodEntry]
    private let initialLoadOutcome: LoadOutcome

    var nextResult: Result<Void, RepositoryError> = .success(())

    /// When `true`, successful writes also update `entriesPublisher` (list first, then
    /// success), like the real repositories. Use it when a view model reacts to the list.
    var echoesWrites = false

    private(set) var added: [MoodEntry] = []
    private(set) var updated: [MoodEntry] = []
    private(set) var deletedIDs: [MoodEntry.ID] = []
    private(set) var deleteAllCount = 0
    private(set) var replacements: [[MoodEntry]] = []

    /// - Parameter emitsImmediately: `true` (default) publishes `entries` and `loadOutcome`
    ///   right away. `false` publishes nothing until `finishLoading()` is called.
    init(entries: [MoodEntry] = [], loadOutcome: LoadOutcome? = nil, emitsImmediately: Bool = true) {
        initialEntries = entries
        initialLoadOutcome = loadOutcome ?? .loaded(count: entries.count)
        if emitsImmediately { finishLoading() }
    }

    var entriesPublisher: AnyPublisher<[MoodEntry], Never> {
        entriesSubject.compactMap { $0 }.eraseToAnyPublisher()
    }

    var loadOutcomePublisher: AnyPublisher<LoadOutcome, Never> {
        loadOutcomeSubject.compactMap { $0 }.eraseToAnyPublisher()
    }

    /// Ends the loading state: publishes the load outcome, then the entries given to `init`,
    /// in the same order as `FileMoodRepository`. Does nothing if loading already finished.
    func finishLoading() {
        guard loadOutcomeSubject.value == nil else { return }
        loadOutcomeSubject.send(initialLoadOutcome)
        entriesSubject.send(initialEntries)
    }

    /// Replaces the published list, as if another screen had changed the data.
    func send(_ entries: [MoodEntry]) {
        entriesSubject.send(entries)
    }

    func add(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError> {
        added.append(entry)
        return respond { entries in
            if !entries.contains(where: { $0.id == entry.id }) { entries.append(entry) }
        }
    }

    func update(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError> {
        updated.append(entry)
        return respond { entries in
            if let index = entries.firstIndex(where: { $0.id == entry.id }) { entries[index] = entry }
        }
    }

    func delete(id: MoodEntry.ID) -> AnyPublisher<Void, RepositoryError> {
        deletedIDs.append(id)
        return respond { entries in entries.removeAll { $0.id == id } }
    }

    func deleteAll() -> AnyPublisher<Void, RepositoryError> {
        deleteAllCount += 1
        return respond { entries in entries.removeAll() }
    }

    func replaceAll(with replacement: [MoodEntry]) -> AnyPublisher<Void, RepositoryError> {
        replacements.append(replacement)
        do {
            let validated = try replacement.validatedJournalReplacement()
            return respond { $0 = validated }
        } catch {
            return Fail(error: error as? RepositoryError ?? .writeFailed(error.localizedDescription))
                .eraseToAnyPublisher()
        }
    }

    private func respond(echo change: (inout [MoodEntry]) -> Void) -> AnyPublisher<Void, RepositoryError> {
        if echoesWrites, case .success = nextResult {
            // The real repository runs a write only after its file is read.
            finishLoading()
            var entries = entriesSubject.value ?? []
            change(&entries)
            entriesSubject.send(entries.sortedNewestFirst())
        }
        return nextResult.publisher.eraseToAnyPublisher()
    }
}
