import Combine
import Foundation

/// Stores mood entries in `entries.json` inside `directory` (ADR 002, 003, 004).
///
/// Concurrency: all file access and the stored entries are confined to the private serial
/// `queue`. The first block on it is the file read, queued from `init`, so no action can
/// save before the existing entries are loaded. The Combine subjects are touched only on
/// the main queue: one `DispatchQueue.main.async` block publishes the new list and then
/// completes the action, so the list always arrives first. (Sending from the background
/// queue while a view model subscribes on main let a `CurrentValueSubject` deliver the same
/// value twice; our own test caught it.)
///
/// `nonisolated` because Xcode 26 makes types `@MainActor` by default and this type works
/// on a background queue (ADR 006). `@unchecked Sendable` records the same promise: the
/// compiler cannot check queue confinement, the tests and code review do.
nonisolated final class FileMoodRepository: MoodRepository, @unchecked Sendable {
    static let fileName = "entries.json"

    /// `Application Support/MoodJournal`, the folder the app uses outside tests.
    static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "MoodJournal")
    }

    let directory: URL
    private var fileURL: URL { directory.appending(path: Self.fileName) }
    private let now: () -> Date
    private let queue = DispatchQueue(label: "mood.repository.io", qos: .userInitiated)

    // Confined to `queue`.
    private var entries: [MoodEntry] = []
    private var readFailure: String?

    // Main queue only.
    private let entriesSubject = CurrentValueSubject<[MoodEntry]?, Never>(nil)
    private let loadOutcomeSubject = CurrentValueSubject<LoadOutcome?, Never>(nil)

    /// - Parameters:
    ///   - directory: folder that holds `entries.json`; created on the first write if missing.
    ///   - now: clock used to name the backup of a corrupt file.
    init(directory: URL = FileMoodRepository.defaultDirectory, now: @escaping () -> Date = Date.init) {
        self.directory = directory
        self.now = now
        queue.async { self.load() }
    }

    deinit { Lifecycle.logDeinit(self) }

    // MARK: - MoodRepository

    var entriesPublisher: AnyPublisher<[MoodEntry], Never> {
        entriesSubject.compactMap { $0 }.eraseToAnyPublisher()
    }

    var loadOutcomePublisher: AnyPublisher<LoadOutcome, Never> {
        loadOutcomeSubject.compactMap { $0 }.eraseToAnyPublisher()
    }

    /// Adding an id that is already stored changes nothing and still succeeds, so a
    /// double-tapped Save can never create a duplicate (History keys its cells by id).
    func add(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError> {
        perform { entries in
            guard !entries.contains(where: { $0.id == entry.id }) else { return }
            entries.append(entry)
        }
    }

    func update(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError> {
        perform { entries in
            guard let index = entries.firstIndex(where: { $0.id == entry.id }) else {
                throw RepositoryError.notFound(entry.id)
            }
            entries[index] = entry
        }
    }

    func delete(id: MoodEntry.ID) -> AnyPublisher<Void, RepositoryError> {
        perform { entries in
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
        perform { entries in
            entries = try replacement.validatedJournalReplacement()
        }
    }

    // MARK: - Store-level helpers (used before a repository exists)

    /// Deletes the store in `directory`, for `-resetData`. Missing files are fine.
    static func removeStore(in directory: URL) throws {
        let url = directory.appending(path: fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    /// Writes `entries` as the whole store in `directory`, for demo seeding.
    static func writeStore(_ entries: [MoodEntry], in directory: URL) throws {
        try write(entries.sortedNewestFirst(), to: directory)
    }

    // MARK: - Private, on `queue`

    /// Runs `change` on a copy of the entries on `queue` and saves it. Then, on the main
    /// queue, publishes the new list and completes the action, in that order.
    /// On any failure nothing changes and nothing is published.
    ///
    /// `Future` runs its closure immediately, so the work is queued even if nobody
    /// subscribes, and the result is kept for a subscriber that arrives later.
    private func perform(
        _ change: @escaping @Sendable (inout [MoodEntry]) throws -> Void
    ) -> AnyPublisher<Void, RepositoryError> {
        Future<Void, RepositoryError> { promise in
            self.queue.async {
                let result = self.applyAndSave(change)
                DispatchQueue.main.async {
                    switch result {
                    case .success(let newEntries):
                        self.entriesSubject.send(newEntries)
                        promise(.success(()))
                    case .failure(let error):
                        promise(.failure(error))
                    }
                }
            }
        }
        .eraseToAnyPublisher()
    }

    /// On `queue`: the new, saved list, or why nothing changed.
    private func applyAndSave(
        _ change: (inout [MoodEntry]) throws -> Void
    ) -> Result<[MoodEntry], RepositoryError> {
        if let readFailure {
            return .failure(.readFailed(readFailure))
        }
        var updated = entries
        do {
            try change(&updated)
        } catch let error as RepositoryError {
            return .failure(error)
        } catch {
            return .failure(.writeFailed(error.localizedDescription))
        }
        updated = updated.sortedNewestFirst()
        do {
            try Self.write(updated, to: directory)
        } catch {
            return .failure(.writeFailed(error.localizedDescription))
        }
        entries = updated
        return .success(updated)
    }

    private func load() {
        let outcome = readStore()
        let loaded = entries
        DispatchQueue.main.async {
            self.loadOutcomeSubject.send(outcome)
            self.entriesSubject.send(loaded)
        }
    }

    /// The four load cases from ADR 002, plus a file written by a newer app version.
    private func readStore() -> LoadOutcome {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return .loaded(count: 0)
        }

        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            // The file is there but unreadable: keep it untouched and refuse writes.
            readFailure = error.localizedDescription
            return .readFailed(error.localizedDescription)
        }

        // Read the version first: a newer app may store entries this version cannot decode,
        // and such a file must be kept, not treated as corrupt.
        if let header = try? JSONDecoder().decode(StoredEntries.Header.self, from: data),
           header.schemaVersion > StoredEntries.currentSchemaVersion {
            let message = "Unsupported schema version \(header.schemaVersion)"
            readFailure = message
            return .readFailed(message)
        }

        let stored: StoredEntries
        do {
            stored = try JSONDecoder().decode(StoredEntries.self, from: data)
        } catch {
            return recoverFromCorruptFile()
        }

        entries = stored.entries.sortedNewestFirst()
        return .loaded(count: entries.count)
    }

    private func recoverFromCorruptFile() -> LoadOutcome {
        let stamp = now().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)
            .dateSeparator(.omitted).timeSeparator(.omitted))
        var backup = directory.appending(path: "entries.corrupt-\(stamp).json")
        if FileManager.default.fileExists(atPath: backup.path) {
            backup = directory.appending(path: "entries.corrupt-\(stamp)-\(UUID().uuidString.prefix(8)).json")
        }
        do {
            try FileManager.default.moveItem(at: fileURL, to: backup)
        } catch {
            // Could not move it aside: refuse writes rather than overwrite it.
            readFailure = error.localizedDescription
            return .readFailed(error.localizedDescription)
        }
        entries = []
        return .recoveredFromCorruptFile(backup: backup)
    }

    private static func write(_ entries: [MoodEntry], to directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(StoredEntries(entries: entries))
        // Encrypted until the first unlock after a reboot (Apple's default for app data).
        // Not `.completeFileProtection`: that also locks the file whenever the screen is
        // locked, so a save just before locking, or a later background action, would fail.
        try data.write(
            to: directory.appending(path: fileName),
            options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        )
    }
}
