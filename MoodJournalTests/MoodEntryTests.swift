import XCTest
@testable import MoodJournal

final class MoodEntryTests: XCTestCase {
    func testRoundTripKeepsFractionalSeconds() throws {
        let entry = Fixtures.entry(mood: .great, tags: [.work, .sport], note: "Ran 5 km")

        let data = try JSONEncoder().encode(entry)
        let decoded = try JSONDecoder().decode(MoodEntry.self, from: data)

        XCTAssertEqual(decoded, entry)
        XCTAssertEqual(decoded.date.timeIntervalSinceReferenceDate, entry.date.timeIntervalSinceReferenceDate)
    }

    func testRoundTripWithWeather() throws {
        var entry = Fixtures.entry()
        entry.weather = WeatherSnapshot(condition: .rain, temperatureC: 7.5)

        let decoded = try JSONDecoder().decode(MoodEntry.self, from: JSONEncoder().encode(entry))

        XCTAssertEqual(decoded.weather, WeatherSnapshot(condition: .rain, temperatureC: 7.5))
    }

    /// ADR 006: the model must be usable off the main actor, because the repository
    /// encodes it on its background queue.
    func testEncodesAndDecodesOnBackgroundQueue() {
        let entry = Fixtures.entry(tags: [.friends])
        let done = expectation(description: "background round trip")
        DispatchQueue.global(qos: .userInitiated).async {
            XCTAssertFalse(Thread.isMainThread)
            let data = try? JSONEncoder().encode(entry)
            let decoded = data.flatMap { try? JSONDecoder().decode(MoodEntry.self, from: $0) }
            XCTAssertEqual(decoded, entry)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testDecodesWithoutWeatherKey() throws {
        let json = """
        {"id":"00000000-0000-0000-0000-000000000001","date":0,"mood":2,"tags":["sleep"],"note":"tired"}
        """

        let entry = try JSONDecoder().decode(MoodEntry.self, from: Data(json.utf8))

        XCTAssertNil(entry.weather)
        XCTAssertEqual(entry.mood, .bad)
        XCTAssertEqual(entry.tags, [.sleep])
        XCTAssertEqual(entry.date, Date(timeIntervalSinceReferenceDate: 0))
    }

    func testRejectsMoodOutsideOneToFive() {
        let json = """
        {"id":"00000000-0000-0000-0000-000000000001","date":0,"mood":7,"tags":[],"note":""}
        """
        XCTAssertThrowsError(try JSONDecoder().decode(MoodEntry.self, from: Data(json.utf8)))
    }

    func testMoodLevelsAreOneToFiveWithDistinctEmoji() {
        XCTAssertEqual(MoodLevel.allCases.map(\.rawValue), [1, 2, 3, 4, 5])
        XCTAssertEqual(Set(MoodLevel.allCases.map(\.emoji)).count, 5)
        XCTAssertTrue(MoodLevel.allCases.allSatisfy { !$0.title.isEmpty })
    }

    func testTagsHaveTitlesAndSymbols() {
        XCTAssertEqual(MoodTag.allCases.map(\.rawValue), ["sleep", "work", "sport", "friends", "study"])
        XCTAssertEqual(MoodTag.work.title, "Work")
        XCTAssertTrue(MoodTag.allCases.allSatisfy { !$0.symbolName.isEmpty })
    }

    func testSortedNewestFirstBreaksTiesById() {
        let older = Fixtures.entry(daysAgo: 2)
        let sameTimeA = Fixtures.entry(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!)
        let sameTimeB = Fixtures.entry(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!)

        let sorted = [older, sameTimeB, sameTimeA].sortedNewestFirst()

        XCTAssertEqual(sorted.map(\.id), [sameTimeA.id, sameTimeB.id, older.id])
    }
}
