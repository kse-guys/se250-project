import Combine
import XCTest
@testable import MoodJournal

/// Each test gets its own, not-yet-created folder (pattern from HW4's FavoritesStoreTests).
@MainActor
final class FileMoodRepositoryTests: XCTestCase {
    private var directory: URL!
    private var fileURL: URL { directory.appending(path: FileMoodRepository.fileName) }

    override func setUp() {
        super.setUp()
        directory = Fixtures.temporaryFolder()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory.deletingLastPathComponent())
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeRepository() -> FileMoodRepository {
        FileMoodRepository(directory: directory, now: { Fixtures.referenceDate })
    }

    /// Creates a repository and waits until its initial read has finished.
    private func makeLoadedRepository() -> FileMoodRepository {
        let repository = makeRepository()
        XCTAssertNotNil(awaitValue(repository.loadOutcomePublisher))
        return repository
    }

    private func currentEntries(_ repository: MoodRepository) -> [MoodEntry]? {
        awaitValue(repository.entriesPublisher)
    }

    private func writeRawFile(_ contents: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(contents.utf8).write(to: fileURL)
    }

    // MARK: - Loading

    func testNoFileLoadsEmpty() {
        let repository = makeRepository()

        XCTAssertEqual(awaitValue(repository.loadOutcomePublisher), .loaded(count: 0))
        XCTAssertEqual(currentEntries(repository), [])
    }

    func testFirstPublishedValueIsTheStoredListNotAnEmptyOne() throws {
        let stored = [Fixtures.entry(daysAgo: 1), Fixtures.entry(daysAgo: 2)]
        try FileMoodRepository.writeStore(stored, in: directory)
        let repository = makeRepository()

        var values: [[MoodEntry]] = []
        let received = expectation(description: "first value")
        let cancellable = repository.entriesPublisher.sink { values.append($0); received.fulfill() }
        wait(for: [received], timeout: 2)
        cancellable.cancel()

        XCTAssertEqual(values.first, stored)
    }

    /// The review's blocker: a save queued before the read must not wipe existing entries.
    func testAddRightAfterInitKeepsExistingEntries() throws {
        let existing = Fixtures.entry(daysAgo: 3)
        try FileMoodRepository.writeStore([existing], in: directory)
        let new = Fixtures.entry()

        let repository = makeRepository()
        XCTAssertNil(awaitCompletion(repository.add(new)))

        XCTAssertEqual(currentEntries(repository), [new, existing])
        XCTAssertEqual(currentEntries(FileMoodRepository(directory: directory)), [new, existing])
    }

    // MARK: - Saving

    func testFirstWriteCreatesTheFolder() {
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
        let repository = makeRepository()

        XCTAssertNil(awaitCompletion(repository.add(Fixtures.entry())))

        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testEntriesPersistAcrossInstances() {
        let entry = Fixtures.entry(mood: .great, tags: [.friends], note: "Dinner with friends")
        XCTAssertNil(awaitCompletion(makeRepository().add(entry)))

        let reloaded = makeRepository()

        XCTAssertEqual(awaitValue(reloaded.loadOutcomePublisher), .loaded(count: 1))
        XCTAssertEqual(currentEntries(reloaded), [entry])
    }

    func testEntriesArePublishedNewestFirstWithStableTies() {
        let repository = makeRepository()
        let old = Fixtures.entry(daysAgo: 5)
        let tieB = Fixtures.entry(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!)
        let tieA = Fixtures.entry(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!)

        for entry in [old, tieB, tieA] {
            XCTAssertNil(awaitCompletion(repository.add(entry)))
        }

        XCTAssertEqual(currentEntries(repository)?.map(\.id), [tieA.id, tieB.id, old.id])
    }

    func testNewListArrivesBeforeSuccess() {
        let repository = makeLoadedRepository()
        var events: [String] = []
        var cancellables = Set<AnyCancellable>()
        repository.entriesPublisher
            .sink { events.append("list(\($0.count))") }
            .store(in: &cancellables)
        _ = awaitValue(repository.entriesPublisher)
        events.removeAll()

        let done = expectation(description: "added")
        repository.add(Fixtures.entry())
            .sink(receiveCompletion: { _ in done.fulfill() }, receiveValue: { events.append("success") })
            .store(in: &cancellables)
        wait(for: [done], timeout: 2)

        XCTAssertEqual(events, ["list(1)", "success"])
    }

    func testValuesAreDeliveredOnTheMainThread() {
        let repository = makeRepository()
        var cancellables = Set<AnyCancellable>()
        let listOnMain = expectation(description: "list on main")
        let resultOnMain = expectation(description: "result on main")

        repository.entriesPublisher
            .dropFirst()
            .sink { _ in
                XCTAssertTrue(Thread.isMainThread)
                listOnMain.fulfill()
            }
            .store(in: &cancellables)
        repository.add(Fixtures.entry())
            .sink(receiveCompletion: { _ in
                XCTAssertTrue(Thread.isMainThread)
                resultOnMain.fulfill()
            }, receiveValue: {})
            .store(in: &cancellables)

        wait(for: [listOnMain, resultOnMain], timeout: 2)
    }

    func testAddWithoutSubscriberIsStillSaved() {
        let repository = makeRepository()
        let entry = Fixtures.entry()

        _ = repository.add(entry)

        XCTAssertEqual(awaitValue(repository.entriesPublisher, where: { !$0.isEmpty }), [entry])
        XCTAssertEqual(currentEntries(makeRepository()), [entry])
    }

    func testAddingTheSameIdTwiceStoresItOnce() {
        let repository = makeRepository()
        let entry = Fixtures.entry()

        XCTAssertNil(awaitCompletion(repository.add(entry)))
        XCTAssertNil(awaitCompletion(repository.add(entry)), "a repeated add still succeeds")

        XCTAssertEqual(currentEntries(makeRepository()), [entry])
    }

    func testFiftyAddsInARowAreAllStored() {
        let repository = makeRepository()
        let entries = (0..<50).map { Fixtures.entry(daysAgo: Double($0)) }
        var cancellables = Set<AnyCancellable>()
        let allDone = expectation(description: "all adds finished")
        allDone.expectedFulfillmentCount = entries.count

        for entry in entries {
            repository.add(entry)
                .sink(receiveCompletion: { _ in allDone.fulfill() }, receiveValue: {})
                .store(in: &cancellables)
        }
        wait(for: [allDone], timeout: 5)

        XCTAssertEqual(currentEntries(repository), entries)
        XCTAssertEqual(currentEntries(makeRepository())?.count, 50)
    }

    // MARK: - Update and delete

    func testUpdateChangesTheStoredEntry() {
        var entry = Fixtures.entry(mood: .bad)
        let repository = makeRepository()
        XCTAssertNil(awaitCompletion(repository.add(entry)))
        entry.mood = .good
        entry.tags = [.sleep]

        XCTAssertNil(awaitCompletion(repository.update(entry)))

        XCTAssertEqual(currentEntries(makeRepository()), [entry])
    }

    func testUpdateUnknownEntryFailsAndChangesNothing() {
        let repository = makeRepository()
        let existing = Fixtures.entry()
        XCTAssertNil(awaitCompletion(repository.add(existing)))
        let before = currentEntries(repository)
        let unknown = Fixtures.entry()

        XCTAssertEqual(awaitCompletion(repository.update(unknown)), .notFound(unknown.id))

        XCTAssertEqual(currentEntries(repository), before)
    }

    func testDeleteRemovesOnlyThatEntry() {
        let repository = makeRepository()
        let keep = Fixtures.entry(daysAgo: 1)
        let remove = Fixtures.entry(daysAgo: 2)
        XCTAssertNil(awaitCompletion(repository.add(keep)))
        XCTAssertNil(awaitCompletion(repository.add(remove)))

        XCTAssertNil(awaitCompletion(repository.delete(id: remove.id)))

        XCTAssertEqual(currentEntries(makeRepository()), [keep])
    }

    func testDeleteUnknownIdFails() {
        let repository = makeLoadedRepository()
        let unknownID = UUID()

        XCTAssertEqual(awaitCompletion(repository.delete(id: unknownID)), .notFound(unknownID))
    }

    func testDeleteAllEmptiesTheFile() {
        let repository = makeRepository()
        XCTAssertNil(awaitCompletion(repository.add(Fixtures.entry())))

        XCTAssertNil(awaitCompletion(repository.deleteAll()))

        XCTAssertEqual(currentEntries(repository), [])
        XCTAssertEqual(currentEntries(makeRepository()), [])
    }

    func testReplaceAllPublishesOneSortedListAndPersistsIt() throws {
        try FileMoodRepository.writeStore([Fixtures.entry()], in: directory)
        let repository = makeLoadedRepository()
        let newest = Fixtures.entry()
        let oldest = Fixtures.entry(daysAgo: 1)
        var published: [[MoodEntry]] = []
        let subscription = repository.entriesPublisher.dropFirst().sink { published.append($0) }

        XCTAssertNil(awaitCompletion(repository.replaceAll(with: [oldest, newest])))
        XCTAssertEqual(published, [[newest, oldest]])
        XCTAssertEqual(currentEntries(makeRepository()), [newest, oldest])
        subscription.cancel()
    }

    func testFailedReplacementKeepsTheOldJournalInMemoryAndOnDisk() throws {
        let original = Fixtures.entry()
        try FileMoodRepository.writeStore([original], in: directory)
        let repository = makeLoadedRepository()
        var invalid = Fixtures.entry()
        invalid.weather = WeatherSnapshot(condition: .clear, temperatureC: .infinity)

        guard case .writeFailed = awaitCompletion(repository.replaceAll(with: [invalid])) else {
            return XCTFail("Expected the replacement to fail encoding")
        }
        XCTAssertEqual(currentEntries(repository), [original])
        XCTAssertEqual(currentEntries(makeRepository()), [original])
    }

    // MARK: - Failures

    func testCorruptFileIsBackedUpAndStoreStartsEmpty() throws {
        try writeRawFile("not json")
        let repository = makeRepository()

        let outcome = awaitValue(repository.loadOutcomePublisher)

        guard case .recoveredFromCorruptFile(let backup) = outcome else {
            return XCTFail("Expected recovery, got \(String(describing: outcome))")
        }
        XCTAssertEqual(backup.lastPathComponent, "entries.corrupt-20261201T120000.json")
        XCTAssertEqual(try String(contentsOf: backup, encoding: .utf8), "not json")
        XCTAssertEqual(currentEntries(repository), [])
        XCTAssertNil(awaitCompletion(repository.add(Fixtures.entry())), "the app keeps working after recovery")
    }

    func testUnreadableFileIsLeftAloneAndWritesAreRefused() throws {
        // A folder where the file should be: it exists but cannot be read as data.
        try FileManager.default.createDirectory(at: fileURL, withIntermediateDirectories: true)
        let repository = makeRepository()

        guard case .readFailed = awaitValue(repository.loadOutcomePublisher) else {
            return XCTFail("Expected .readFailed")
        }
        XCTAssertEqual(currentEntries(repository), [])
        guard case .readFailed = awaitCompletion(repository.add(Fixtures.entry())) else {
            return XCTFail("Writes must be refused after a read failure")
        }
        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue, "the unreadable item must not be replaced")
    }

    func testFileFromNewerAppVersionIsNotOverwritten() throws {
        let newer = StoredEntries(entries: [Fixtures.entry()], schemaVersion: StoredEntries.currentSchemaVersion + 1)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let originalData = try JSONEncoder().encode(newer)
        try originalData.write(to: fileURL)
        let repository = makeRepository()

        XCTAssertEqual(awaitValue(repository.loadOutcomePublisher), .readFailed("Unsupported schema version 2"))
        guard case .readFailed = awaitCompletion(repository.add(Fixtures.entry())) else {
            return XCTFail("Writes must be refused")
        }
        XCTAssertEqual(try Data(contentsOf: fileURL), originalData)
    }

    func testNewerFileThatCannotBeDecodedIsKeptNotTreatedAsCorrupt() throws {
        // A future app version added a tag this version does not know.
        let json = #"{"schemaVersion":2,"entries":[{"id":"00000000-0000-0000-0000-000000000001","date":0,"mood":3,"tags":["music"],"note":""}]}"#
        try writeRawFile(json)
        let repository = makeRepository()

        XCTAssertEqual(awaitValue(repository.loadOutcomePublisher), .readFailed("Unsupported schema version 2"))
        XCTAssertEqual(try String(contentsOf: fileURL, encoding: .utf8), json, "the newer file must stay in place")
    }

    func testSecondCorruptFileInTheSameSecondGetsItsOwnBackup() throws {
        try writeRawFile("first broken file")
        XCTAssertNotNil(awaitValue(makeRepository().loadOutcomePublisher))
        try writeRawFile("second broken file")

        let outcome = awaitValue(makeRepository().loadOutcomePublisher)

        guard case .recoveredFromCorruptFile(let backup) = outcome else {
            return XCTFail("Expected recovery, got \(String(describing: outcome))")
        }
        XCTAssertNotEqual(backup.lastPathComponent, "entries.corrupt-20261201T120000.json")
        XCTAssertEqual(try String(contentsOf: backup, encoding: .utf8), "second broken file")
        let backups = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.hasPrefix("entries.corrupt-") }
        XCTAssertEqual(backups.count, 2, "the first backup must not be overwritten")
    }

    func testFailedWriteReportsErrorAndChangesNothing() throws {
        // The folder path is an existing regular file, so the folder cannot be created.
        try FileManager.default.createDirectory(at: directory.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("I am a file".utf8).write(to: directory)
        let repository = makeRepository()
        XCTAssertEqual(awaitValue(repository.loadOutcomePublisher), .loaded(count: 0))

        guard case .writeFailed = awaitCompletion(repository.add(Fixtures.entry())) else {
            return XCTFail("Expected .writeFailed")
        }

        XCTAssertEqual(currentEntries(repository), [])
    }

    // MARK: - Store helpers and memory

    func testRemoveStoreDeletesTheFileAndIgnoresAMissingOne() throws {
        try FileMoodRepository.writeStore([Fixtures.entry()], in: directory)

        try FileMoodRepository.removeStore(in: directory)
        try FileMoodRepository.removeStore(in: directory)

        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testWriteStoreIsReadBackSorted() throws {
        let old = Fixtures.entry(daysAgo: 4)
        let new = Fixtures.entry(daysAgo: 1)

        try FileMoodRepository.writeStore([old, new], in: directory)

        XCTAssertEqual(currentEntries(makeRepository()), [new, old])
    }
}
