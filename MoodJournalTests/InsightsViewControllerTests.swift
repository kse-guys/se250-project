import Combine
import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class InsightsViewControllerTests: XCTestCase {
    private var windows: [UIWindow] = []

    override func tearDown() {
        windows.removeAll()
        super.tearDown()
    }

    private func makeNavigation(
        factory: @escaping MoodWeatherFactory
    ) -> (UINavigationController, InsightsViewController) {
        let controller = makeController(factory: factory)
        let navigation = UINavigationController(rootViewController: controller)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        windows.append(window)
        controller.view.layoutIfNeeded()
        return (navigation, controller)
    }

    private func makeController(
        repository: MockMoodRepository? = nil,
        factory: MoodWeatherFactory? = nil
    ) -> InsightsViewController {
        let viewModel = InsightsViewModel(
            repository: repository ?? MockMoodRepository(),
            now: { Fixtures.referenceDate },
            dayChanges: Empty().eraseToAnyPublisher()
        )
        return InsightsViewController(viewModel: viewModel, makeMoodWeather: factory ?? { UIViewController() })
    }

    private func card(in controller: UIViewController) -> UIButton? {
        find("insights.moodWeather", in: controller.view) as? UIButton
    }

    private func find(_ identifier: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == identifier { return view }
        return view.subviews.lazy.compactMap { self.find(identifier, in: $0) }.first
    }

    func testFailedReadReplacesLoadingWithErrorMessage() throws {
        let repository = MockMoodRepository(loadOutcome: .readFailed("disk error"), emitsImmediately: false)
        let controller = makeController(repository: repository)
        controller.loadViewIfNeeded()
        let loading = try XCTUnwrap(find("insights.loading", in: controller.view))
        XCTAssertFalse(loading.isHidden)

        repository.finishLoading()

        let error = try XCTUnwrap(find("insights.error", in: controller.view) as? UILabel)
        XCTAssertFalse(error.isHidden)
        XCTAssertEqual(error.text, RepositoryError.readFailed("disk error").localizedDescription)
        XCTAssertTrue(loading.isHidden)
        XCTAssertNil(find("insights.empty", in: controller.view))
    }

    func testOldEntriesShowADistinctMessageUntilANewMoodIsLogged() throws {
        let repository = MockMoodRepository(entries: [Fixtures.entry(daysAgo: 31)])
        let controller = makeController(repository: repository)
        controller.loadViewIfNeeded()

        let message = try XCTUnwrap(find("insights.noRecentEntries", in: controller.view) as? UILabel)
        XCTAssertFalse(message.isHidden)
        XCTAssertEqual(message.text, "No moods logged in the last 30 days.")

        repository.send([Fixtures.entry()])

        XCTAssertTrue(message.isHidden)
    }

    func testPodiumShowsEveryTagTiedForAPlaceAndListsTheLowestSeparately() throws {
        let repository = MockMoodRepository(entries: [
            Fixtures.entry(mood: .great, tags: [.sleep, .work, .sport, .friends]),
            Fixtures.entry(mood: .awful, tags: [.study])
        ])
        let controller = makeController(repository: repository)
        controller.loadViewIfNeeded()

        let fourth = try XCTUnwrap(find("insights.tags.position.4", in: controller.view))
        XCTAssertEqual(fourth.accessibilityLabel, "Place 1, Friends")
        let lowest = try XCTUnwrap(find("insights.tags.lowest", in: controller.view) as? UILabel)
        XCTAssertFalse(lowest.superview?.isHidden ?? true)
        XCTAssertTrue(lowest.text?.contains("Study") == true)
    }

    func testLowestRowIsHiddenWhenAllTagsAreOnThePodium() throws {
        let repository = MockMoodRepository(entries: [
            Fixtures.entry(mood: .great, tags: [.sleep]),
            Fixtures.entry(mood: .good, tags: [.work]),
            Fixtures.entry(mood: .bad, tags: [.study])
        ])
        let controller = makeController(repository: repository)
        controller.loadViewIfNeeded()

        let third = try XCTUnwrap(find("insights.tags.position.3", in: controller.view))
        XCTAssertEqual(third.accessibilityLabel, "Place 3, Study")
        let lowest = try XCTUnwrap(find("insights.tags.lowest", in: controller.view))
        XCTAssertTrue(lowest.superview?.isHidden ?? false)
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

    func testControllerIsDeallocated() {
        assertDeallocated({ self.makeController(factory: { UIViewController() }) }) {
            $0.loadViewIfNeeded()
        }
    }
}
