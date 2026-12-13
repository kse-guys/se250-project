import Combine
import XCTest
@testable import MoodJournal

/// Checks the test double itself, so view model tests can trust it.
@MainActor
final class MockMoodRepositoryTests: XCTestCase {
    func testRecordsCallsAndSucceedsByDefault() {
        let mock = MockMoodRepository()
        let entry = Fixtures.entry()

        XCTAssertNil(awaitCompletion(mock.add(entry)))
        XCTAssertNil(awaitCompletion(mock.update(entry)))
        XCTAssertNil(awaitCompletion(mock.delete(id: entry.id)))
        XCTAssertNil(awaitCompletion(mock.deleteAll()))

        XCTAssertEqual(mock.added, [entry])
        XCTAssertEqual(mock.updated, [entry])
        XCTAssertEqual(mock.deletedIDs, [entry.id])
        XCTAssertEqual(mock.deleteAllCount, 1)
    }

    func testReturnsConfiguredFailure() {
        let mock = MockMoodRepository()
        mock.nextResult = .failure(.writeFailed("disk full"))

        XCTAssertEqual(awaitCompletion(mock.add(Fixtures.entry())), .writeFailed("disk full"))
    }

    func testEchoesWritesWhenAsked() {
        let mock = MockMoodRepository()
        mock.echoesWrites = true
        let original = Fixtures.entry(mood: .bad)
        var entry = original
        var received: [[MoodEntry]] = []
        let cancellable = mock.entriesPublisher.sink { received.append($0) }

        XCTAssertNil(awaitCompletion(mock.add(entry)))
        entry.mood = .good
        XCTAssertNil(awaitCompletion(mock.update(entry)))
        XCTAssertNil(awaitCompletion(mock.delete(id: entry.id)))

        XCTAssertEqual(received, [[], [original], [entry], []])
        cancellable.cancel()
    }

    func testDoesNotEchoFailedWrites() {
        let mock = MockMoodRepository()
        mock.echoesWrites = true
        mock.nextResult = .failure(.writeFailed("disk full"))

        _ = awaitCompletion(mock.add(Fixtures.entry()))

        XCTAssertEqual(awaitValue(mock.entriesPublisher), [])
    }

    func testPublishesSentEntriesImmediately() {
        let mock = MockMoodRepository()
        let entry = Fixtures.entry()
        var received: [[MoodEntry]] = []
        let cancellable = mock.entriesPublisher.sink { received.append($0) }

        mock.send([entry])

        XCTAssertEqual(received, [[], [entry]])
        cancellable.cancel()
    }

    func testPublishesNothingUntilLoadingFinishesWhenAsked() {
        let entry = Fixtures.entry()
        let mock = MockMoodRepository(entries: [entry], emitsImmediately: false)
        var events: [String] = []
        let outcomes = mock.loadOutcomePublisher.sink { events.append("outcome \($0)") }
        let lists = mock.entriesPublisher.sink { events.append("entries \($0.count)") }

        XCTAssertEqual(events, [])

        mock.finishLoading()
        mock.finishLoading()

        XCTAssertEqual(events, ["outcome \(LoadOutcome.loaded(count: 1))", "entries 1"])
        outcomes.cancel()
        lists.cancel()
    }

    func testEchoedWriteWhileLoadingFinishesLoadingFirst() {
        let existing = Fixtures.entry(mood: .bad)
        let mock = MockMoodRepository(entries: [existing], emitsImmediately: false)
        mock.echoesWrites = true
        let added = Fixtures.entry(mood: .good)
        var received: [[MoodEntry]] = []
        let cancellable = mock.entriesPublisher.sink { received.append($0) }

        XCTAssertNil(awaitCompletion(mock.add(added)))

        XCTAssertEqual(received.count, 2)
        XCTAssertEqual(received.first, [existing])
        XCTAssertEqual(Set(received.last?.map(\.id) ?? []), [existing.id, added.id])
        cancellable.cancel()
    }
}
