import XCTest
@testable import MoodJournal

@MainActor
final class MoodWeatherCalculatorTests: XCTestCase {
    private func entry(
        _ mood: MoodLevel,
        _ condition: WeatherSnapshot.Condition?,
        temp: Double = 10
    ) -> MoodEntry {
        var entry = Fixtures.entry(mood: mood)
        if let condition {
            entry.weather = WeatherSnapshot(condition: condition, temperatureC: temp)
        }
        return entry
    }

    private func entries(_ n: Int, _ mood: MoodLevel, _ condition: WeatherSnapshot.Condition) -> [MoodEntry] {
        (0..<n).map { _ in entry(mood, condition) }
    }

    func testAlwaysSixConditionsInOrder() {
        let expected: [WeatherSnapshot.Condition] = [.clear, .cloudy, .rain, .snow, .fog, .storm]
        XCTAssertEqual(MoodWeatherCalculator.order, expected)
        XCTAssertEqual(MoodWeatherCalculator.summaries([]).map(\.condition), expected)
        XCTAssertEqual(MoodWeatherCalculator.summaries([entry(.good, .rain)]).map(\.condition), expected)
    }

    func testEntriesWithoutWeatherIgnored() {
        let result = MoodWeatherCalculator.summaries([entry(.great, nil), entry(.bad, .rain)])
        XCTAssertEqual(result.map(\.count).reduce(0, +), 1)
        XCTAssertEqual(result.first { $0.condition == .rain }?.count, 1)
        XCTAssertTrue(MoodWeatherCalculator.temperatureCurve([entry(.great, nil)]).isEmpty)
    }

    func testAverageAndHalfUpRounding() {
        let s = MoodWeatherCalculator.summaries([entry(.okay, .clear), entry(.good, .clear)])
        let clear = s.first { $0.condition == .clear }
        XCTAssertEqual(clear?.averageMood, 3.5)
        XCTAssertEqual(clear?.roundedMood, .good)

        let s2 = MoodWeatherCalculator.summaries([entry(.bad, .snow), entry(.okay, .snow)])
        XCTAssertEqual(s2.first { $0.condition == .snow }?.roundedMood, .okay)
    }

    func testEmptyConditionHasNilAverage() {
        let fog = MoodWeatherCalculator.summaries([entry(.good, .rain)]).first { $0.condition == .fog }
        XCTAssertEqual(fog, WeatherSummary(condition: .fog, count: 0, averageMood: nil, roundedMood: nil))
    }

    func testTemperatureBins() {
        let curve = MoodWeatherCalculator.temperatureCurve([
            entry(.good, .clear, temp: -5.9),
            entry(.good, .clear, temp: -0.1),
            entry(.good, .clear, temp: 1.9),
        ])
        XCTAssertEqual(curve.map(\.bucketStart), [-6, -2, 0])
    }

    func testCurveSortedAndOnlyNonEmptyBins() {
        let curve = MoodWeatherCalculator.temperatureCurve([
            entry(.great, .clear, temp: 20.5),
            entry(.bad, .rain, temp: 3.0),
            entry(.good, .clear, temp: 21.9),
        ])
        XCTAssertEqual(curve, [
            TemperaturePoint(bucketStart: 2, averageMood: 2, count: 1),
            TemperaturePoint(bucketStart: 20, averageMood: 4.5, count: 2),
        ])
    }

    func testBestNeedsAtLeastThreeEntries() {
        let s = MoodWeatherCalculator.summaries(entries(2, .great, .clear) + entries(3, .okay, .rain))
        XCTAssertEqual(MoodWeatherCalculator.bestCondition(s), .rain)
    }

    func testBestTieUsesFixedOrder() {
        let s = MoodWeatherCalculator.summaries(entries(3, .good, .storm) + entries(3, .good, .cloudy))
        XCTAssertEqual(MoodWeatherCalculator.bestCondition(s), .cloudy)
    }

    func testBestNilWhenNoneQualifies() {
        let s = MoodWeatherCalculator.summaries(entries(2, .great, .clear))
        XCTAssertNil(MoodWeatherCalculator.bestCondition(s))
        XCTAssertNil(MoodWeatherCalculator.bestCondition([]))
    }

    func testAdjectives() {
        XCTAssertEqual(MoodWeatherCalculator.order.map(MoodWeatherCalculator.adjective),
                       ["clear", "cloudy", "rainy", "snowy", "foggy", "stormy"])
    }

    func testBlendEndpointsMidpointAndClamp() {
        let a = RGBA(r: 0, g: 0.2, b: 1, a: 1)
        let b = RGBA(r: 1, g: 0.6, b: 0, a: 0)
        XCTAssertEqual(blend(a, b, t: 0), a)
        XCTAssertEqual(blend(a, b, t: 1), b)
        let mid = blend(a, b, t: 0.5)
        XCTAssertEqual(mid.r, 0.5, accuracy: 1e-9)
        XCTAssertEqual(mid.g, 0.4, accuracy: 1e-9)
        XCTAssertEqual(mid.b, 0.5, accuracy: 1e-9)
        XCTAssertEqual(mid.a, 0.5, accuracy: 1e-9)
        XCTAssertEqual(blend(a, b, t: -3), a)
        XCTAssertEqual(blend(a, b, t: 7), b)
    }
}
