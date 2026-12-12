import Combine
import Foundation

/// Stores mood entries in `entries.json` inside `directory` (ADR 002, 003, 004).
///
/// Concurrency: all file access and all mutable state are confined to the private serial
/// `queue`. The first block on it is the file read, queued from `init`, so no action can
/// save before the existing entries are loaded. Results are delivered on the main queue.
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

    // Written on `queue`; subscribers receive values on the main queue.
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

    deinit {
        #if DEBUG
        print("deinit FileMoodRepository")
        #endif
    }

    // MARK: - MoodRepository

    var entriesPublisher: AnyPublisher<[MoodEntry], Never> {
        entriesSubject
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    var loadOutcomePublisher: AnyPublisher<LoadOutcome, Never> {
        loadOutcomeSubject
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    func add(_ entry: MoodEntry) -> AnyPublisher<Void, RepositoryError> {
        perform { entries in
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
        perform { entries in
            entries.removeAll()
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

    /// Runs `change` on a copy of the entries on `queue`. The copy is saved, then published,
    /// then the action succeeds, in that order. On any failure nothing changes.
    ///
    /// `Future` runs its closure immediately, so the work is queued even if nobody
    /// subscribes, and the result is kept for a subscriber that arrives later.
    private func perform(
        _ change: @escaping @Sendable (inout [MoodEntry]) throws -> Void
    ) -> AnyPublisher<Void, RepositoryError> {
        Future<Void, RepositoryError> { promise in
            self.queue.async {
                if let readFailure = self.readFailure {
                    promise(.failure(.readFailed(readFailure)))
                    return
                }
                var updated = self.entries
                do {
                    try change(&updated)
                } catch let error as RepositoryError {
                    promise(.failure(error))
                    return
                } catch {
                    promise(.failure(.writeFailed(error.localizedDescription)))
                    return
                }
                updated = updated.sortedNewestFirst()
                do {
                    try Self.write(updated, to: self.directory)
                } catch {
                    promise(.failure(.writeFailed(error.localizedDescription)))
                    return
                }
                self.entries = updated
                self.entriesSubject.send(updated)
                promise(.success(()))
            }
        }
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
    }

    private func load() {
        let outcome = readStore()
        loadOutcomeSubject.send(outcome)
        entriesSubject.send(entries)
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

        let stored: StoredEntries
        do {
            stored = try JSONDecoder().decode(StoredEntries.self, from: data)
        } catch {
            return recoverFromCorruptFile()
        }

        guard stored.schemaVersion <= StoredEntries.currentSchemaVersion else {
            // Written by a newer version of the app: never overwrite it with older code.
            let message = "Unsupported schema version \(stored.schemaVersion)"
            readFailure = message
            return .readFailed(message)
        }

        entries = stored.entries.sortedNewestFirst()
        return .loaded(count: entries.count)
    }

    private func recoverFromCorruptFile() -> LoadOutcome {
        let stamp = now().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)
            .dateSeparator(.omitted).timeSeparator(.omitted))
        let backup = directory.appending(path: "entries.corrupt-\(stamp).json")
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
        try data.write(to: directory.appending(path: fileName), options: .atomic)
    }
}
