import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class WeatherComponentsTests: XCTestCase {
    private let light = UITraitCollection(userInterfaceStyle: .light)
    private let dark = UITraitCollection(userInterfaceStyle: .dark)

    // MARK: - WeatherStyle

    func testSymbolNamesForAllConditions() {
        let expected: [WeatherSnapshot.Condition: String] = [
            .clear: "sun.max.fill", .cloudy: "cloud.fill", .rain: "cloud.rain.fill",
            .snow: "snowflake", .fog: "cloud.fog.fill", .storm: "cloud.bolt.rain.fill",
        ]
        XCTAssertEqual(expected.count, WeatherSnapshot.Condition.allCases.count)
        for condition in WeatherSnapshot.Condition.allCases {
            XCTAssertEqual(WeatherStyle.symbolName(condition), expected[condition])
            XCTAssertNotNil(UIImage(systemName: WeatherStyle.symbolName(condition)))
        }
    }

    func testTextContrastAtLeast4_5OnEveryBackgroundLightAndDark() {
        for condition in WeatherSnapshot.Condition.allCases {
            for traits in [light, dark] {
                let ratio = contrastRatio(
                    WeatherStyle.textColor(condition).resolvedColor(with: traits),
                    WeatherStyle.background(condition).resolvedColor(with: traits)
                )
                XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(condition) \(traits.userInterfaceStyle.rawValue): \(ratio)")
            }
        }
    }

    func testRGBAResolvesForTraits() {
        for condition in WeatherSnapshot.Condition.allCases {
            XCTAssertNotEqual(WeatherStyle.rgba(condition, traits: light), WeatherStyle.rgba(condition, traits: dark))
        }
    }

    // MARK: - WeatherSkyView

    func testSkyAnimatingAddsEmitterBirth() {
        for condition in [WeatherSnapshot.Condition.rain, .snow, .fog, .storm] {
            let sut = WeatherSkyView(condition: condition)
            sut.frame = CGRect(x: 0, y: 0, width: 300, height: 400)
            sut.layoutIfNeeded()
            sut.setAnimating(true, reduceMotion: false)
            XCTAssertFalse(sut.emitterLayers.isEmpty, "\(condition)")
            for emitter in sut.emitterLayers {
                XCTAssertFalse(emitter.emitterCells?.isEmpty ?? true)
                for cell in emitter.emitterCells ?? [] {
                    XCTAssertGreaterThan(cell.birthRate, 0, "\(condition)")
                }
            }
        }
    }

    func testSkyKeepsRunningRainWhenAskedToAnimateAgain() throws {
        let sut = WeatherSkyView(condition: .rain)
        sut.frame = CGRect(x: 0, y: 0, width: 300, height: 400)
        sut.setAnimating(true, reduceMotion: false)
        let running = try XCTUnwrap(sut.emitterLayers.first?.emitterCells?.first)

        sut.setAnimating(true, reduceMotion: false)   // a settle or select re-emits the same page

        let after = try XCTUnwrap(sut.emitterLayers.first?.emitterCells?.first)
        XCTAssertTrue(after === running, "the falling rain must not restart from an empty sky")
        XCTAssertGreaterThan(after.birthRate, 0)
    }

    func testSkyReduceMotionHasNoBirthAndNoAnimations() {
        for condition in WeatherSnapshot.Condition.allCases {
            let sut = WeatherSkyView(condition: condition)
            sut.frame = CGRect(x: 0, y: 0, width: 300, height: 400)
            sut.setAnimating(true, reduceMotion: true)
            assertStatic(sut, "\(condition)")
        }
    }

    func testSkyStoppedHasNoBirth() {
        for condition in WeatherSnapshot.Condition.allCases {
            let sut = WeatherSkyView(condition: condition)
            sut.frame = CGRect(x: 0, y: 0, width: 300, height: 400)
            sut.setAnimating(true, reduceMotion: false)
            sut.setAnimating(false, reduceMotion: false)
            assertStatic(sut, "\(condition)")
        }
    }

    func testClearAndCloudyAnimateWhenOn() {
        for condition in [WeatherSnapshot.Condition.clear, .cloudy, .storm] {
            let sut = WeatherSkyView(condition: condition)
            sut.frame = CGRect(x: 0, y: 0, width: 300, height: 400)
            sut.setAnimating(true, reduceMotion: false)
            XCTAssertFalse(animationKeys(in: sut.layer).isEmpty, "\(condition)")
        }
    }

    // MARK: - TemperatureChartView

    func testChartNotEnoughData() {
        let sut = TemperatureChartView()
        sut.render([TemperaturePoint(bucketStart: 2, averageMood: 4, count: 1)])
        XCTAssertTrue(sut.dotLayers.isEmpty)
        XCTAssertFalse(sut.emptyLabel.isHidden)
        XCTAssertEqual(sut.emptyLabel.text, "Not enough data yet")
        XCTAssertEqual(sut.accessibilityLabel, "Not enough data yet")
        sut.render([])
        XCTAssertTrue(sut.dotLayers.isEmpty)
    }

    func testChartDotPerPoint() {
        let sut = TemperatureChartView()
        sut.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        sut.render(points)
        sut.layoutIfNeeded()
        XCTAssertEqual(sut.dotLayers.count, 3)
        XCTAssertTrue(sut.emptyLabel.isHidden)
        sut.render(Array(points.prefix(2)))
        XCTAssertEqual(sut.dotLayers.count, 2)
    }

    func testChartAccessibilityLabel() {
        let sut = TemperatureChartView()
        sut.render(points)
        XCTAssertEqual(sut.accessibilityLabel, "Your mood is highest around 2 °C")
        XCTAssertTrue(sut.isAccessibilityElement)
        XCTAssertEqual(sut.accessibilityIdentifier, "moodWeather.chart")
    }

    func testChartAxisLabelsGrowWithDynamicType() {
        let sut = TemperatureChartView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
        window.isHidden = false
        window.addSubview(sut)
        sut.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        sut.render(points)
        sut.layoutIfNeeded()
        let before = sut.axisLabels.first?.bounds.width ?? 0
        window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        sut.layoutIfNeeded()
        let after = sut.axisLabels.first?.bounds.width ?? 0
        XCTAssertGreaterThan(after, before)
    }

    func testChartColorsFollowAppearanceSwitch() {
        let sut = TemperatureChartView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
        window.isHidden = false
        window.addSubview(sut)
        sut.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        window.overrideUserInterfaceStyle = .light
        sut.render(points)
        sut.layoutIfNeeded()
        let before = sut.lineLayer.strokeColor
        window.overrideUserInterfaceStyle = .dark
        sut.layoutIfNeeded()
        XCTAssertNotEqual(before, sut.lineLayer.strokeColor)
    }

    // MARK: - Lifecycle

    func testComponentsAreDeallocated() {
        assertDeallocated({ GlossySymbolView(symbolName: "sun.max.fill", pointSize: 60) }) { $0.layoutIfNeeded() }
        assertDeallocated({ WeatherSkyView(condition: .storm) }) {
            $0.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
            $0.setAnimating(true, reduceMotion: false)
        }
        assertDeallocated({ TemperatureChartView() }) {
            $0.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
            $0.render(self.points)
            $0.layoutIfNeeded()
        }
    }

    // MARK: - Helpers

    private let points = [
        TemperaturePoint(bucketStart: -2, averageMood: 2.5, count: 3),
        TemperaturePoint(bucketStart: 2, averageMood: 4.5, count: 2),
        TemperaturePoint(bucketStart: 6, averageMood: 3.0, count: 4),
    ]

    private func assertStatic(_ sky: WeatherSkyView, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        for emitter in sky.emitterLayers {
            for cell in emitter.emitterCells ?? [] {
                XCTAssertEqual(cell.birthRate, 0, message, file: file, line: line)
            }
        }
        XCTAssertTrue(animationKeys(in: sky.layer).isEmpty, "\(message) has animations", file: file, line: line)
    }

    private func animationKeys(in layer: CALayer) -> [String] {
        (layer.animationKeys() ?? []) + (layer.sublayers ?? []).flatMap { animationKeys(in: $0) }
    }

    private func luminance(_ color: UIColor) -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func linear(_ c: CGFloat) -> CGFloat { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    private func contrastRatio(_ a: UIColor, _ b: UIColor) -> CGFloat {
        let (hi, lo) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (hi + 0.05) / (lo + 0.05)
    }
}
