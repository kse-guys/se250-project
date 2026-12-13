import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class InMemoryMoodRepositoryTests: XCTestCase {
    func testPublishesInitialEntriesNewestFirstOnALaterMainQueueTurn() {
        let old = Fixtures.entry(daysAgo: 3)
        let new = Fixtures.entry(daysAgo: 1)
        let repository = InMemoryMoodRepository(entries: [old, new])

        var synchronousValue: [MoodEntry]?
        let cancellable = repository.entriesPublisher.sink { synchronousValue = $0 }
        XCTAssertNil(synchronousValue, "must not deliver synchronously, like the file repository")
        cancellable.cancel()

        XCTAssertEqual(awaitValue(repository.entriesPublisher), [new, old])
        XCTAssertEqual(awaitValue(repository.loadOutcomePublisher), .loaded(count: 2))
    }

    func testAddDeliversNewListBeforeSuccess() {
        let repository = InMemoryMoodRepository()
        _ = awaitValue(repository.entriesPublisher)
        var events: [String] = []
        var cancellables = Set<AnyCancellable>()
        repository.entriesPublisher.dropFirst()
            .sink { events.append("list(\($0.count))") }
            .store(in: &cancellables)

        let done = expectation(description: "added")
        repository.add(Fixtures.entry())
            .sink(receiveCompletion: { _ in done.fulfill() }, receiveValue: { events.append("success") })
            .store(in: &cancellables)
        wait(for: [done], timeout: 2)

        XCTAssertEqual(events, ["list(1)", "success"])
    }

    func testAddWithoutSubscriberStillSaves() {
        let repository = InMemoryMoodRepository()
        let entry = Fixtures.entry()

        _ = repository.add(entry)

        XCTAssertEqual(awaitValue(repository.entriesPublisher, where: { !$0.isEmpty }), [entry])
    }

    func testAddingTheSameIdTwiceStoresItOnce() {
        let repository = InMemoryMoodRepository()
        let entry = Fixtures.entry()

        XCTAssertNil(awaitCompletion(repository.add(entry)))
        XCTAssertNil(awaitCompletion(repository.add(entry)))

        XCTAssertEqual(awaitValue(repository.entriesPublisher), [entry])
    }

    func testUpdateReplacesEntry() {
        var entry = Fixtures.entry(mood: .bad)
        let repository = InMemoryMoodRepository(entries: [entry])
        entry.mood = .great
        entry.note = "Better now"

        XCTAssertNil(awaitCompletion(repository.update(entry)))

        XCTAssertEqual(awaitValue(repository.entriesPublisher), [entry])
    }

    func testUpdateUnknownEntryFailsWithoutChanges() {
        let existing = Fixtures.entry()
        let repository = InMemoryMoodRepository(entries: [existing])
        let unknown = Fixtures.entry()

        XCTAssertEqual(awaitCompletion(repository.update(unknown)), .notFound(unknown.id))
        XCTAssertEqual(awaitValue(repository.entriesPublisher), [existing])
    }

    func testDeleteRemovesOnlyThatEntry() {
        let keep = Fixtures.entry(daysAgo: 1)
        let remove = Fixtures.entry(daysAgo: 2)
        let repository = InMemoryMoodRepository(entries: [keep, remove])

        XCTAssertNil(awaitCompletion(repository.delete(id: remove.id)))

        XCTAssertEqual(awaitValue(repository.entriesPublisher), [keep])
    }

    func testDeleteUnknownIdFails() {
        let repository = InMemoryMoodRepository(entries: [Fixtures.entry()])
        let unknownID = UUID()

        XCTAssertEqual(awaitCompletion(repository.delete(id: unknownID)), .notFound(unknownID))
    }

    func testDeleteAllEmptiesTheStore() {
        let repository = InMemoryMoodRepository(entries: [Fixtures.entry(), Fixtures.entry(daysAgo: 1)])

        XCTAssertNil(awaitCompletion(repository.deleteAll()))

        XCTAssertEqual(awaitValue(repository.entriesPublisher), [])
    }
}
