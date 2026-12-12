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

    func testPublishesSentEntriesImmediately() {
        let mock = MockMoodRepository()
        let entry = Fixtures.entry()
        var received: [[MoodEntry]] = []
        let cancellable = mock.entriesPublisher.sink { received.append($0) }

        mock.send([entry])

        XCTAssertEqual(received, [[], [entry]])
        cancellable.cancel()
    }
}
