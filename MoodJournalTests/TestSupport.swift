import Combine
import XCTest
@testable import MoodJournal

/// Fixed dates and entries so tests never depend on "now".
enum Fixtures {
    /// 2026-12-01 12:00:00 UTC plus a fraction of a second, to catch date-precision bugs.
    static let referenceDate = Date(timeIntervalSince1970: 1_795_867_200.123_456)

    static func entry(
        id: UUID = UUID(),
        daysAgo: Double = 0,
        mood: MoodLevel = .good,
        tags: Set<MoodTag> = [],
        note: String = ""
    ) -> MoodEntry {
        MoodEntry(id: id, date: referenceDate.addingTimeInterval(-daysAgo * 86_400), mood: mood, tags: tags, note: note)
    }

    /// A fresh, not-yet-created folder under the temporary directory.
    static func temporaryFolder() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "MoodJournalTests-\(UUID().uuidString)")
            .appending(path: "Store")
    }
}

extension XCTestCase {
    /// Waits until an action publisher completes. Returns `nil` on success, or the error.
    @MainActor
    func awaitCompletion(
        _ publisher: AnyPublisher<Void, RepositoryError>,
        timeout: TimeInterval = 2,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> RepositoryError? {
        let done = expectation(description: "action completes")
        var failure: RepositoryError?
        let cancellable = publisher.sink(receiveCompletion: { completion in
            if case .failure(let error) = completion { failure = error }
            done.fulfill()
        }, receiveValue: { _ in })
        wait(for: [done], timeout: timeout)
        cancellable.cancel()
        return failure
    }

    /// Waits for the first value of `publisher` that matches `predicate`.
    @MainActor
    func awaitValue<Value>(
        _ publisher: AnyPublisher<Value, Never>,
        timeout: TimeInterval = 2,
        where predicate: @escaping (Value) -> Bool = { _ in true },
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Value? {
        let received = expectation(description: "matching value")
        var match: Value?
        let cancellable = publisher.sink { value in
            guard match == nil, predicate(value) else { return }
            match = value
            received.fulfill()
        }
        wait(for: [received], timeout: timeout)
        cancellable.cancel()
        return match
    }
}
