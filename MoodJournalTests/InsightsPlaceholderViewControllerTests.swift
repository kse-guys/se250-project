import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class InsightsPlaceholderViewControllerTests: XCTestCase {
    private var windows: [UIWindow] = []

    override func tearDown() {
        windows.removeAll()
        super.tearDown()
    }

    private func makeNavigation(
        factory: @escaping MoodWeatherFactory
    ) -> (UINavigationController, InsightsPlaceholderViewController) {
        let controller = InsightsPlaceholderViewController(makeMoodWeather: factory)
        let navigation = UINavigationController(rootViewController: controller)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        windows.append(window)
        controller.view.layoutIfNeeded()
        return (navigation, controller)
    }

    private func card(in controller: UIViewController) -> UIButton? {
        find(in: controller.view)
    }

    private func find(in view: UIView) -> UIButton? {
        if let button = view as? UIButton, button.accessibilityIdentifier == "insights.moodWeather" { return button }
        return view.subviews.lazy.compactMap { self.find(in: $0) }.first
    }

    func testCardIdentifierAndLabel() throws {
        let (_, controller) = makeNavigation(factory: { UIViewController() })
        let card = try XCTUnwrap(card(in: controller))
        XCTAssertEqual(card.accessibilityLabel, "Mood & Weather")
        XCTAssertTrue(card.accessibilityTraits.contains(.button))
        XCTAssertEqual(controller.title, "Insights")
    }

    func testCardPushesFactoryViewController() throws {
        let pushed = UIViewController()
        let (navigation, controller) = makeNavigation(factory: { pushed })
        let card = try XCTUnwrap(card(in: controller))
        card.sendActions(for: .touchUpInside)
        XCTAssertTrue(navigation.topViewController === pushed)
    }

    func testPlaceholderIsDeallocated() {
        assertDeallocated({ InsightsPlaceholderViewController(makeMoodWeather: { UIViewController() }) }) {
            $0.loadViewIfNeeded()
        }
    }
}
