import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class MoodBallViewTests: XCTestCase {
    private let light = UITraitCollection(userInterfaceStyle: .light)
    private let dark = UITraitCollection(userInterfaceStyle: .dark)
    private var sut: MoodBallView!

    override func setUpWithError() throws {
        sut = MoodBallView(mood: .great, size: .medium)
    }

    override func tearDownWithError() throws {
        sut = nil
    }

    func testEveryMoodHasDifferentLightAndDarkBaseColor() {
        for mood in MoodLevel.allCases {
            let lightColor = mood.baseColor.resolvedColor(with: light)
            let darkColor = mood.baseColor.resolvedColor(with: dark)
            XCTAssertNotEqual(lightColor, darkColor, "\(mood.title) has the same color in both appearances")
        }
    }

    func testFiveMoodColorsAreDistinct() {
        let colors = MoodLevel.allCases.map { $0.baseColor.resolvedColor(with: light) }
        for (index, color) in colors.enumerated() {
            for other in colors[(index + 1)...] {
                XCTAssertNotEqual(color, other)
            }
        }
    }

    func testBaseColorContrastsWithCardAtLeastThreeToOneInBothAppearances() {
        for mood in MoodLevel.allCases {
            for traits in [light, dark] {
                let ratio = contrastRatio(
                    mood.baseColor.resolvedColor(with: traits),
                    Theme.card.resolvedColor(with: traits)
                )
                XCTAssertGreaterThanOrEqual(ratio, 3, "\(mood.title) contrast \(ratio)")
            }
        }
    }

    func testAccessibilityLabelIsMoodTitle() {
        XCTAssertEqual(sut.accessibilityLabel, "Great")
        XCTAssertTrue(sut.isAccessibilityElement)
    }

    func testChangingMoodUpdatesLabel() {
        sut.mood = .awful
        XCTAssertEqual(sut.accessibilityLabel, "Awful")
    }

    func testCollisionBoundsAreEllipse() {
        XCTAssertEqual(sut.collisionBoundsType, .ellipse)
    }

    func testSizesAreSquareWithSpecifiedDiameter() {
        XCTAssertEqual(MoodBallView(mood: .okay, size: .small).intrinsicContentSize, CGSize(width: 28, height: 28))
        XCTAssertEqual(MoodBallView(mood: .okay, size: .medium).intrinsicContentSize, CGSize(width: 44, height: 44))
        XCTAssertEqual(MoodBallView(mood: .okay, size: .large).intrinsicContentSize, CGSize(width: 96, height: 96))
    }

    func testBallIsDeallocated() {
        assertDeallocated({ MoodBallView(mood: .okay, size: .large) }) { $0.layoutIfNeeded() }
    }

    // MARK: - Shimmer

    func testShimmerAddsAnimationWhenOn() {
        sut.setShimmering(true)

        XCTAssertTrue(sut.isShimmering)
        XCTAssertNotNil(shimmerAnimation(of: sut), "the highlight sweep runs under the key \"shimmer\"")
    }

    func testShimmerOffRemovesAnimation() {
        sut.setShimmering(true)

        sut.setShimmering(false)

        XCTAssertFalse(sut.isShimmering)
        XCTAssertNil(shimmerAnimation(of: sut))
    }

    func testShimmerIsReaddedWhenBallReturnsToAWindow() throws {
        let window = try makeWindow()
        window.addSubview(sut)
        sut.setShimmering(true)
        // UIKit drops layer animations when a view leaves the window or the app is backgrounded.
        sut.layer.sublayers?.forEach { $0.removeAnimation(forKey: "shimmer") }

        sut.removeFromSuperview()
        window.addSubview(sut)

        XCTAssertNotNil(shimmerAnimation(of: sut))
        window.isHidden = true
    }

    // MARK: - Dark Mode

    func testGradientColorsFollowAppearanceChangeWhileInWindow() throws {
        let window = try makeWindow()
        window.overrideUserInterfaceStyle = .light
        window.addSubview(sut)
        sut.layoutIfNeeded()
        let lightColors = try XCTUnwrap(ballGradient(of: sut).colors as? [CGColor])

        window.overrideUserInterfaceStyle = .dark
        sut.layoutIfNeeded()

        let darkColors = try XCTUnwrap(ballGradient(of: sut).colors as? [CGColor])
        XCTAssertNotEqual(lightColors, darkColors, "CGColors must be re-resolved for Dark Mode")
        XCTAssertEqual(darkColors.last, MoodLevel.great.baseColor.resolvedColor(with: dark).cgColor)
        window.isHidden = true
    }

    // MARK: - Helpers

    private func makeWindow() throws -> UIWindow {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first,
            "the test host has no window scene"
        )
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
        window.makeKeyAndVisible()
        return window
    }

    private func shimmerAnimation(of ball: MoodBallView) -> CAAnimation? {
        ball.layer.sublayers?.lazy.compactMap { $0.animation(forKey: "shimmer") }.first
    }

    private func ballGradient(of ball: MoodBallView) throws -> CAGradientLayer {
        let layers = ball.layer.sublayers?.compactMap { $0 as? CAGradientLayer } ?? []
        return try XCTUnwrap(layers.first { $0.type == .radial }, "the ball has no radial gradient")
    }

    // MARK: - WCAG contrast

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
