import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class MoodWeatherViewControllerTests: XCTestCase {
    private var windows: [UIWindow] = []

    override func tearDown() {
        windows.removeAll()
        super.tearDown()
    }

    private func weatherEntries(_ condition: WeatherSnapshot.Condition, mood: MoodLevel, count: Int) -> [MoodEntry] {
        (0..<count).map { _ in
            var entry = Fixtures.entry(mood: mood)
            entry.weather = WeatherSnapshot(condition: condition, temperatureC: 10)
            return entry
        }
    }

    /// Rain is the best condition, so the screen opens on the rain page (index 2).
    private func makeScreen(
        entries: [MoodEntry]? = nil,
        repository: MockMoodRepository? = nil,
        reduceMotion: Bool = false
    ) -> MoodWeatherViewController {
        let repository = repository ?? MockMoodRepository(entries: entries ?? weatherEntries(.rain, mood: .great, count: 3))
        let controller = MoodWeatherViewController(
            viewModel: MoodWeatherViewModel(repository: repository),
            motion: FixedMotionPreferences(reduceMotion: reduceMotion)
        )
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        windows.append(window)
        controller.view.layoutIfNeeded()
        return controller
    }

    private func skyRate(_ controller: MoodWeatherViewController, page: Int) -> Float? {
        let cell = controller.collectionView.cellForItem(at: IndexPath(item: page, section: 0)) as? WeatherPageCell
        return cell?.sky?.emitterLayers.first?.emitterCells?.first?.birthRate
    }

    private func components(_ color: UIColor?) -> [CGFloat] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color?.getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b, a]
    }

    func testSixPages() {
        let controller = makeScreen()
        XCTAssertEqual(controller.collectionView.numberOfItems(inSection: 0), 6)
    }

    func testOpensOnTheBestPage() {
        let controller = makeScreen()
        let width = controller.collectionView.bounds.width
        XCTAssertEqual(controller.collectionView.contentOffset.x, width * 2, accuracy: 0.5)
        XCTAssertEqual(controller.selectorView.highlightedIndex, 2)
    }

    func testSelectorFollowsProgrammaticScroll() {
        let controller = makeScreen()
        let width = controller.collectionView.bounds.width

        controller.collectionView.contentOffset = CGPoint(x: width * 4, y: 0)

        XCTAssertEqual(controller.selectorView.highlightedIndex, 4)
        XCTAssertTrue(controller.selectorView.buttons[4].isSelected)
        XCTAssertTrue(controller.selectorView.buttons[4].accessibilityTraits.contains(.selected))
        XCTAssertFalse(controller.selectorView.buttons[2].accessibilityTraits.contains(.selected))
    }

    func testSelectorTapScrollsAndSelects() {
        let controller = makeScreen()
        let width = controller.collectionView.bounds.width

        controller.selectorView.buttons[4].sendActions(for: .touchUpInside)

        let deadline = Date().addingTimeInterval(3)
        while abs(controller.collectionView.contentOffset.x - width * 4) > 0.5, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        XCTAssertEqual(controller.collectionView.contentOffset.x, width * 4, accuracy: 0.5)
        XCTAssertEqual(controller.selectorView.highlightedIndex, 4)
    }

    func testSettlingSelectsPageInViewModel() {
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository(entries: weatherEntries(.rain, mood: .great, count: 3)))
        let controller = MoodWeatherViewController(viewModel: viewModel, motion: FixedMotionPreferences(reduceMotion: false))
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        controller.view.layoutIfNeeded()
        let width = controller.collectionView.bounds.width

        controller.collectionView.contentOffset = CGPoint(x: width * 5, y: 0)
        controller.scrollViewDidEndDecelerating(controller.collectionView)

        XCTAssertEqual(viewModel.state.selectedIndex, 5)
    }

    func testRotationKeepsTheSelectedPageAligned() throws {
        let controller = makeScreen()
        let window = try XCTUnwrap(windows.last)
        let portraitWidth = controller.collectionView.bounds.width
        controller.collectionView.contentOffset = CGPoint(x: portraitWidth * 4, y: 0)
        controller.scrollViewDidEndDecelerating(controller.collectionView)

        window.frame = CGRect(x: 0, y: 0, width: 844, height: 390)   // rotate to landscape
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()

        let width = controller.collectionView.bounds.width
        XCTAssertEqual(width, 844, accuracy: 0.5)
        let itemWidth = (controller.collectionView.collectionViewLayout as? UICollectionViewFlowLayout)?.itemSize.width
        XCTAssertEqual(itemWidth ?? 0, width, accuracy: 0.5, "one page fills the new width")
        XCTAssertEqual(controller.collectionView.contentOffset.x, width * 4, accuracy: 0.5)
        XCTAssertEqual(controller.selectorView.highlightedIndex, 4)
    }

    func testDragEndingWithoutDecelerationSelectsPage() {
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository(entries: weatherEntries(.rain, mood: .great, count: 3)))
        let controller = MoodWeatherViewController(viewModel: viewModel, motion: FixedMotionPreferences(reduceMotion: false))
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        controller.view.layoutIfNeeded()
        let width = controller.collectionView.bounds.width

        controller.collectionView.contentOffset = CGPoint(x: width * 1, y: 0)
        controller.scrollViewDidEndDragging(controller.collectionView, willDecelerate: true)
        XCTAssertEqual(viewModel.state.selectedIndex, 2, "still moving: nothing settles yet")

        controller.scrollViewDidEndDragging(controller.collectionView, willDecelerate: false)
        XCTAssertEqual(viewModel.state.selectedIndex, 1)
    }

    func testBackgroundBlendsMidScroll() {
        let controller = makeScreen()
        let width = controller.collectionView.bounds.width
        let traits = controller.traitCollection

        controller.collectionView.contentOffset = CGPoint(x: width * 0.5, y: 0)

        let mixed = blend(
            WeatherStyle.rgba(.clear, traits: traits),
            WeatherStyle.rgba(.cloudy, traits: traits),
            t: 0.5
        )
        let expected = [CGFloat(mixed.r), CGFloat(mixed.g), CGFloat(mixed.b), CGFloat(mixed.a)]
        for (actual, wanted) in zip(components(controller.view.backgroundColor), expected) {
            XCTAssertEqual(actual, wanted, accuracy: 0.002)
        }
    }

    func testEmptyStateShown() {
        let controller = makeScreen(entries: [Fixtures.entry()])

        XCTAssertFalse(controller.emptyLabel.isHidden)
        XCTAssertTrue(controller.collectionView.isHidden)
        XCTAssertTrue(controller.selectorView.isHidden)
        XCTAssertTrue(controller.loadingIndicator.isHidden)
    }

    func testLoadingIndicatorShown() {
        let controller = makeScreen(repository: MockMoodRepository(emitsImmediately: false))

        XCTAssertTrue(controller.loadingIndicator.isAnimating)
        XCTAssertFalse(controller.loadingIndicator.isHidden)
        XCTAssertTrue(controller.emptyLabel.isHidden)
        XCTAssertTrue(controller.collectionView.isHidden)
    }

    func testReadFailureShowsErrorAndHidesPages() {
        let controller = makeScreen(repository: MockMoodRepository(loadOutcome: .readFailed("disk error")))

        let errorLabel = controller.errorLabel
        XCTAssertEqual(errorLabel.accessibilityIdentifier, "moodWeather.error")
        XCTAssertTrue(errorLabel.isDescendant(of: controller.view))
        XCTAssertFalse(errorLabel.isHidden)
        XCTAssertEqual(errorLabel.text, RepositoryError.readFailed("disk error").errorDescription)
        XCTAssertTrue(errorLabel.adjustsFontForContentSizeCategory)
        XCTAssertTrue(controller.emptyLabel.isHidden, "not the \"no weather data\" empty state")
        XCTAssertTrue(controller.collectionView.isHidden)
        XCTAssertTrue(controller.selectorView.isHidden)
        XCTAssertTrue(controller.loadingIndicator.isHidden)
    }

    func testErrorLabelHiddenAfterSuccessfulLoad() {
        let controller = makeScreen()

        XCTAssertTrue(controller.errorLabel.isHidden)
    }

    func testOnlyVisibleSkyAnimates() {
        let controller = makeScreen()
        let width = controller.collectionView.bounds.width
        XCTAssertGreaterThan(skyRate(controller, page: 2) ?? 0, 0)

        // 2.4 pages in: rain is the settled page, snow is partly visible (a particle sky too).
        controller.collectionView.contentOffset = CGPoint(x: width * 2.4, y: 0)
        controller.collectionView.layoutIfNeeded()
        XCTAssertGreaterThan(skyRate(controller, page: 2) ?? 0, 0)
        XCTAssertEqual(skyRate(controller, page: 3), 0)

        // Settle on snow: it animates, rain stops.
        controller.collectionView.contentOffset = CGPoint(x: width * 3, y: 0)
        controller.collectionView.layoutIfNeeded()
        controller.scrollViewDidEndDecelerating(controller.collectionView)
        XCTAssertGreaterThan(skyRate(controller, page: 3) ?? 0, 0)
        if let rain = skyRate(controller, page: 2) { XCTAssertEqual(rain, 0) }
    }

    func testReduceMotionNoSkyAnimation() {
        let controller = makeScreen(reduceMotion: true)

        XCTAssertEqual(skyRate(controller, page: 2), 0)
    }

    func testPageTextAndAccessibility() {
        let controller = makeScreen(entries: weatherEntries(.rain, mood: .good, count: 3) + weatherEntries(.clear, mood: .bad, count: 1))
        let rain = controller.collectionView.cellForItem(at: IndexPath(item: 2, section: 0))
        XCTAssertEqual(rain?.accessibilityLabel, "Rain. Average mood 4.0, Good. 3 entries.")

        controller.collectionView.contentOffset = .zero
        controller.collectionView.layoutIfNeeded()
        let clear = controller.collectionView.cellForItem(at: IndexPath(item: 0, section: 0))
        XCTAssertEqual(clear?.accessibilityLabel, "Clear. Average mood 2.0, Bad. 1 entry.")

        controller.collectionView.contentOffset = CGPoint(x: controller.collectionView.bounds.width * 4, y: 0)
        controller.collectionView.layoutIfNeeded()
        let fog = controller.collectionView.cellForItem(at: IndexPath(item: 4, section: 0))
        XCTAssertEqual(fog?.accessibilityLabel, "Fog. No foggy days logged yet.")
    }

    func testIdentifiersPresent() {
        let controller = makeScreen()
        for condition in WeatherSnapshot.Condition.allCases {
            XCTAssertNotNil(
                controller.selectorView.buttons.first { $0.accessibilityIdentifier == "moodWeather.selector.\(condition.rawValue)" },
                condition.rawValue
            )
        }
        XCTAssertEqual(controller.chartView.accessibilityIdentifier, "moodWeather.chart")
        XCTAssertEqual(controller.emptyLabel.accessibilityIdentifier, "moodWeather.empty")
        let rain = controller.collectionView.cellForItem(at: IndexPath(item: 2, section: 0))
        XCTAssertEqual(rain?.accessibilityIdentifier, "moodWeather.page.rain")
    }

    func testViewControllerIsDeallocated() {
        assertDeallocated({
            MoodWeatherViewController(
                viewModel: MoodWeatherViewModel(repository: MockMoodRepository()),
                motion: FixedMotionPreferences(reduceMotion: false)
            )
        }, after: { $0.loadViewIfNeeded() })
    }

    /// Hosts `child` in a parent that forces a content size category, in a window of the given size.
    private func host(_ child: UIViewController, size: CGSize, category: UIContentSizeCategory) {
        let parent = UIViewController()
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = parent
        parent.addChild(child)
        child.view.frame = parent.view.bounds
        child.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        parent.view.addSubview(child.view)
        child.didMove(toParent: parent)
        child.traitOverrides.preferredContentSizeCategory = category
        window.makeKeyAndVisible()
        windows.append(window)
        child.view.layoutIfNeeded()
    }

    func testSmallScreenWithHugeTextKeepsPagerUsable() {
        let controller = MoodWeatherViewController(
            viewModel: MoodWeatherViewModel(repository: MockMoodRepository(entries: weatherEntries(.rain, mood: .great, count: 3))),
            motion: FixedMotionPreferences(reduceMotion: false)
        )
        host(controller, size: CGSize(width: 320, height: 568), category: .accessibilityExtraExtraExtraLarge)
        controller.view.layoutIfNeeded()

        XCTAssertGreaterThanOrEqual(controller.collectionView.bounds.height, MoodWeatherViewController.minimumPagerHeight)
        XCTAssertGreaterThan((controller.collectionView.collectionViewLayout as? UICollectionViewFlowLayout)?.itemSize.height ?? 0, 0)
    }

    func testValueLabelScalesWithDynamicType() {
        func valuePointSize(_ category: UIContentSizeCategory) -> CGFloat {
            let cell = WeatherPageCell(frame: CGRect(x: 0, y: 0, width: 390, height: 400))
            cell.configure(WeatherSummary(condition: .rain, count: 3, averageMood: 4, roundedMood: .good))
            let controller = UIViewController()
            controller.view.addSubview(cell)
            host(controller, size: CGSize(width: 390, height: 844), category: category)
            cell.layoutIfNeeded()
            return cell.contentView.findLabel(text: "4.0")?.font.pointSize ?? 0
        }
        XCTAssertGreaterThan(valuePointSize(.accessibilityExtraLarge), valuePointSize(.large))
    }
}

private extension UIView {
    func findLabel(text: String) -> UILabel? {
        if let label = self as? UILabel, label.text == text { return label }
        return subviews.lazy.compactMap { $0.findLabel(text: text) }.first
    }
}
