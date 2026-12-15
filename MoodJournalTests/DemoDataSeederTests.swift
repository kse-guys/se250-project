import XCTest
@testable import MoodJournal

final class DemoDataSeederTests: XCTestCase {
    /// UTC calendar and a fixed "now", so results never depend on the machine or the time of day.
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private let now = Fixtures.referenceDate

    private func makeEntries(seed: UInt64 = DemoDataSeeder.defaultSeed, now: Date? = nil) -> [MoodEntry] {
        DemoDataSeeder.makeEntries(now: now ?? self.now, calendar: calendar, seed: seed)
    }

    func testSameInputsGiveIdenticalEntries() {
        XCTAssertEqual(makeEntries(), makeEntries())
    }

    func testDifferentSeedGivesDifferentEntries() {
        XCTAssertNotEqual(makeEntries(seed: 1).map(\.mood), makeEntries(seed: 2).map(\.mood))
    }

    func testAllEntriesFallWithinTheLast45DaysAndNotInTheFuture() throws {
        let entries = makeEntries()
        let oldestAllowed = try XCTUnwrap(calendar.date(byAdding: .day, value: -(DemoDataSeeder.dayCount - 1),
                                                         to: calendar.startOfDay(for: now)))

        XCTAssertGreaterThan(entries.count, DemoDataSeeder.dayCount / 2)
        XCTAssertTrue(entries.allSatisfy { $0.date <= now && $0.date >= oldestAllowed })
    }

    func testEarlyMorningNowStillGivesNoFutureEntries() throws {
        let earlyMorning = try XCTUnwrap(calendar.date(bySettingHour: 0, minute: 30, second: 0, of: now))

        let entries = makeEntries(now: earlyMorning)

        XCTAssertTrue(entries.allSatisfy { $0.date <= earlyMorning })
    }

    func testLastSevenDaysAllHaveEntriesForTheStreak() throws {
        try assertStreak(at: now)
    }

    /// Review finding: just after midnight, today's entries must not slip into yesterday.
    func testStreakHoldsJustAfterMidnight() throws {
        let startOfToday = calendar.startOfDay(for: now)
        try assertStreak(at: startOfToday)
        try assertStreak(at: startOfToday.addingTimeInterval(30 * 60))
        for seed: UInt64 in 1...20 {
            try assertStreak(at: startOfToday.addingTimeInterval(10 * 60), seed: seed)
        }
    }

    private func assertStreak(at now: Date, seed: UInt64 = DemoDataSeeder.defaultSeed,
                              file: StaticString = #filePath, line: UInt = #line) throws {
        let entries = makeEntries(seed: seed, now: now)
        let days = Set(entries.map { calendar.startOfDay(for: $0.date) })
        XCTAssertTrue(entries.allSatisfy { $0.date <= now }, "future entry", file: file, line: line)
        for offset in 0..<DemoDataSeeder.guaranteedStreakDays {
            let day = try XCTUnwrap(calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: now)))
            XCTAssertTrue(days.contains(day), "no entry \(offset) days ago (seed \(seed))", file: file, line: line)
        }
    }

    func testEntriesAreNewestFirstWithFixedIds() {
        let entries = makeEntries()

        XCTAssertEqual(entries, entries.sortedNewestFirst())
        XCTAssertEqual(entries.first?.id, UUID(uuidString: "D0000000-0000-0000-0000-000000000001"))
        XCTAssertEqual(entries.map(\.id), (1...entries.count).map(DemoDataSeeder.demoID))
    }

    func testDataIsVariedEnoughForInsights() {
        let entries = makeEntries()
        let usedTags = entries.reduce(into: Set<MoodTag>()) { $0.formUnion($1.tags) }

        XCTAssertEqual(usedTags, Set(MoodTag.allCases))
        XCTAssertGreaterThanOrEqual(Set(entries.map(\.mood)).count, 4)
        XCTAssertTrue(entries.contains { !$0.note.isEmpty })
    }

    func testSeededGeneratorRepeatsForTheSameSeed() {
        var first = SeededGenerator(seed: 42)
        var second = SeededGenerator(seed: 42)

        XCTAssertEqual((0..<5).map { _ in first.next() }, (0..<5).map { _ in second.next() })
    }
}
