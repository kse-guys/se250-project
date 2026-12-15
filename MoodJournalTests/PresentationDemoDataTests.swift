import XCTest
@testable import MoodJournal

final class PresentationDemoDataTests: XCTestCase {
    /// UTC calendar and a fixed "now", so results never depend on the machine or the time of day.
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private let now = Fixtures.referenceDate

    private func makeEntries(seed: UInt64 = DemoDataSeeder.defaultSeed, now: Date? = nil) -> [MoodEntry] {
        PresentationDemoData.makeEntries(now: now ?? self.now, calendar: calendar, seed: seed)
    }

    private func todayEntries(_ entries: [MoodEntry], now: Date? = nil) -> [MoodEntry] {
        entries.filter { calendar.isDate($0.date, inSameDayAs: now ?? self.now) }
    }

    func testSameInputsGiveIdenticalEntries() {
        XCTAssertEqual(makeEntries(), makeEntries())
    }

    func testEntriesAreNewestFirst() {
        let entries = makeEntries()
        XCTAssertEqual(entries, entries.sortedNewestFirst())
    }

    func testEveryEntryHasWeatherInRangeRoundedToATenth() throws {
        for entry in makeEntries() {
            let weather = try XCTUnwrap(entry.weather, "entry \(entry.id) has no weather")
            XCTAssertTrue(PresentationDemoData.temperatureRange.contains(weather.temperatureC))
            let tenths = weather.temperatureC * 10
            XCTAssertEqual(tenths, tenths.rounded(), accuracy: 1e-9)
        }
    }

    func testTodayHasExactlyFiveEntriesInTheStatedOrder() {
        let today = todayEntries(makeEntries()).sorted { $0.date < $1.date }

        XCTAssertEqual(today.map(\.mood), [.good, .okay, .great, .bad, .good])
        XCTAssertEqual(today.map(\.id), (1...5).map(PresentationDemoData.todayID))
        XCTAssertTrue(today.allSatisfy { !$0.tags.isEmpty })
    }

    func testTodayIsSpreadEvenlyFromMidnightToNow() {
        let start = calendar.startOfDay(for: now)
        let step = now.timeIntervalSince(start) / 6
        let today = todayEntries(makeEntries()).sorted { $0.date < $1.date }

        for (index, entry) in today.enumerated() {
            XCTAssertEqual(entry.date.timeIntervalSince(start), Double(index + 1) * step, accuracy: 0.001)
        }
    }

    func testFiveEntriesAndNothingInTheFutureAtThreeMinutesPastMidnight() {
        let early = calendar.startOfDay(for: now).addingTimeInterval(3 * 60)
        let entries = makeEntries(now: early)
        let today = todayEntries(entries, now: early).sorted { $0.date < $1.date }

        XCTAssertTrue(entries.allSatisfy { $0.date <= early })
        XCTAssertEqual(today.map(\.mood), PresentationDemoData.todayMoods)
        for (older, newer) in zip(today, today.dropFirst()) {
            XCTAssertGreaterThanOrEqual(newer.date.timeIntervalSince(older.date), 1)
        }
    }

    /// In the first seconds after midnight there is no room for 5 entries 1 s apart; they may
    /// spill into yesterday, but none is ever in the future and ids stay unique.
    func testNothingIsInTheFutureAtMidnight() {
        let midnight = calendar.startOfDay(for: now)
        let entries = makeEntries(now: midnight)

        XCTAssertTrue(entries.allSatisfy { $0.date <= midnight })
        XCTAssertEqual(Set(entries.map(\.id)).count, entries.count)
    }

    func testIdsAreUnique() {
        let entries = makeEntries()
        XCTAssertEqual(Set(entries.map(\.id)).count, entries.count)
    }

    func testEarlierDaysMatchTheSeederExceptForWeather() {
        let start = calendar.startOfDay(for: now)
        let seeded = DemoDataSeeder.makeEntries(now: now, calendar: calendar).filter { $0.date < start }
        let presented = makeEntries().filter { $0.date < start }

        XCTAssertFalse(seeded.isEmpty)
        XCTAssertEqual(presented.map { entry in
            var entry = entry
            entry.weather = nil
            return entry
        }, seeded)
    }

    func testClearIsTheMostCommonWeatherOnGoodDays() throws {
        let good = makeEntries().filter { $0.mood.rawValue >= MoodLevel.good.rawValue }
        let counts = Dictionary(grouping: good.compactMap(\.weather?.condition), by: { $0 }).mapValues(\.count)

        let mostCommon = try XCTUnwrap(counts.max { $0.value < $1.value })
        XCTAssertEqual(mostCommon.key, .clear)
    }
}
