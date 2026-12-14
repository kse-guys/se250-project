import XCTest
@testable import MoodJournal

final class InsightsCalculatorTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Kyiv")!
        return calendar
    }()

    // Kyiv has a 23-hour day on March 29, 2026.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: 30, hour: 12))!
    }

    private func entry(daysAgo: Int, mood: MoodLevel, tags: Set<MoodTag> = []) -> MoodEntry {
        let date = calendar.date(byAdding: .day, value: -daysAgo, to: now)!
        return MoodEntry(date: date, mood: mood, tags: tags)
    }

    private func calculate(_ entries: [MoodEntry]) -> MoodInsights {
        InsightsCalculator.calculate(entries, asOf: now, calendar: calendar)
    }

    func testEmptyJournalHasNoAveragesOrTagsAndSevenChartGaps() {
        let result = calculate([])
        XCTAssertNil(result.weeklyAverage)
        XCTAssertNil(result.monthlyAverage)
        XCTAssertEqual(result.currentStreak, 0)
        XCTAssertTrue(result.bestTags.isEmpty)
        XCTAssertTrue(result.worstTags.isEmpty)
        XCTAssertEqual(result.weeklyChart.map(\.averageMood), Array(repeating: nil, count: 7))
    }

    func testAveragesGiveEqualWeightToEachLoggedDay() {
        let result = calculate([
            entry(daysAgo: 1, mood: .awful), entry(daysAgo: 0, mood: .great),
            entry(daysAgo: 1, mood: .great)
        ])
        XCTAssertEqual(result.weeklyAverage, 4)
        XCTAssertEqual(result.monthlyAverage, 4)
        XCTAssertEqual(result.weeklyChart.map(\.averageMood), [nil, nil, nil, nil, nil, 3, 5])
        XCTAssertTrue(result.bestTags.isEmpty)
        XCTAssertTrue(result.worstTags.isEmpty)
    }

    func testSevenAndThirtyDayWindowsIncludeTheirFirstLocalDay() {
        let result = calculate([
            entry(daysAgo: 6, mood: .great), entry(daysAgo: 7, mood: .good),
            entry(daysAgo: 29, mood: .okay), entry(daysAgo: 30, mood: .awful)
        ])
        XCTAssertEqual(result.weeklyChart.map(\.averageMood), [5, nil, nil, nil, nil, nil, nil])
        XCTAssertEqual(result.weeklyAverage, 5)
        XCTAssertEqual(result.monthlyAverage, 4)
    }

    func testLocalMidnightsAcrossDaylightSavingTime() {
        let startToday = calendar.startOfDay(for: now)
        let result = calculate([
            MoodEntry(date: startToday, mood: .great),
            MoodEntry(date: startToday.addingTimeInterval(-1), mood: .bad)
        ])
        let days = result.weeklyChart.map(\.day)
        XCTAssertEqual(days.map { calendar.component(.day, from: $0) }, Array(24...30))
        XCTAssertEqual(days[6].timeIntervalSince(days[5]), 23 * 3600)
        XCTAssertEqual(result.weeklyChart.suffix(2).map(\.averageMood), [2, 5])
        XCTAssertEqual(result.currentStreak, 2)
    }

    func testStreakCountsDistinctDaysAndEndsAtTheFirstGap() {
        let history = [1, 2, 4].map { entry(daysAgo: $0, mood: .okay) }
        XCTAssertEqual(calculate(history).currentStreak, 2)
        let today = [MoodLevel.good, .bad].map { entry(daysAgo: 0, mood: $0) }
        XCTAssertEqual(calculate(history + today).currentStreak, 3)
        XCTAssertEqual(calculate([entry(daysAgo: 2, mood: .good)]).currentStreak, 0)
    }

    func testStreakCanExtendBeyondMonthlyWindow() {
        let history = (0..<35).map { entry(daysAgo: $0, mood: .good) }
        XCTAssertEqual(calculate(history).currentStreak, 35)
    }

    func testTagsUseEachTaggedEntryInTheLastThirtyDays() {
        let result = calculate([
            entry(daysAgo: 0, mood: .great, tags: [.sleep, .sport]),
            entry(daysAgo: 0, mood: .great, tags: [.sleep]),
            entry(daysAgo: 1, mood: .awful, tags: [.sleep]),
            entry(daysAgo: 29, mood: .okay, tags: [.work]),
            entry(daysAgo: 30, mood: .awful, tags: [.friends])
        ])
        // Sleep averages 11/3 per entry. Day weighting would tie sleep with work.
        XCTAssertEqual(result.bestTags, [.sport])
        XCTAssertEqual(result.worstTags, [.work])
    }

    func testTiedTagsAppearInStableCaseOrderAtBothExtremes() {
        let entries = [
            entry(daysAgo: 0, mood: .good, tags: [.study, .sleep]),
            entry(daysAgo: 1, mood: .good, tags: [.work])
        ]
        let result = calculate(entries)
        let expected: [MoodTag] = [.sleep, .work, .study]
        XCTAssertEqual(result.bestTags, expected)
        XCTAssertEqual(result.worstTags, expected)
        XCTAssertEqual(calculate(Array(entries.reversed())), result)
    }

    func testAsOfCutoffExcludesLaterEntriesEvenOnTheSameDay() {
        let result = calculate([
            MoodEntry(date: now, mood: .good, tags: [.work]),
            MoodEntry(date: now.addingTimeInterval(1), mood: .awful, tags: [.study]),
            entry(daysAgo: -1, mood: .bad, tags: [.study])
        ])
        XCTAssertEqual(result.weeklyAverage, 4)
        XCTAssertEqual(result.monthlyAverage, 4)
        XCTAssertEqual(result.worstTags, [.work])
        XCTAssertEqual(result.currentStreak, 1)
    }
}
