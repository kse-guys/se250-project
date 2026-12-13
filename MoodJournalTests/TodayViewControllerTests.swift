import Combine
import UIKit
import XCTest
@testable import MoodJournal

/// Records what the Today screen asks of its container, without any physics.
@MainActor
final class SpyContainer: UIView, MoodContainerView {
    private(set) var applied: [JarUpdate] = []
    private(set) var placed: [[JarBall]] = []
    private(set) var tilts: [CGVector] = []
    private(set) var reduceMotionFlags: [Bool] = []

    func apply(_ update: JarUpdate, reduceMotion: Bool) {
        applied.append(update)
        reduceMotionFlags.append(reduceMotion)
    }
    func setBalls(_ balls: [JarBall]) { placed.append(balls) }
    func setTilt(_ gravity: CGVector) { tilts.append(gravity) }

    func reset() {
        applied = []
        placed = []
        tilts = []
        reduceMotionFlags = []
    }
}

@MainActor
final class TodayViewControllerTests: XCTestCase {
    private var repository: MockMoodRepository!
    private var container: SpyContainer!
    private var motion: FixedMotionPreferences!
    private var tilt: FakeTiltProvider!
    private var appearance: InMemoryAppearanceStore!
    private var requestedModes: [EntryFormMode]!
    /// What the fake factory returns. A plain controller by default.
    private var makeForm: ((EntryFormMode) -> UIViewController)!
    /// The dismiss callback Today passed to the factory last time.
    private var formOnDismiss: (() -> Void)?
    private var window: UIWindow?
    private var viewModel: TodayViewModel!
    private var sut: TodayViewController!

    override func setUpWithError() throws {
        container = SpyContainer()
        motion = FixedMotionPreferences(reduceMotion: false)
        tilt = FakeTiltProvider()
        appearance = InMemoryAppearanceStore()
        requestedModes = []
        makeForm = { _ in UIViewController() }
    }

    override func tearDownWithError() throws {
        window?.isHidden = true
        window = nil
        sut = nil
        viewModel = nil
        repository = nil
        container = nil
        motion = nil
        tilt = nil
        appearance = nil
        requestedModes = nil
        makeForm = nil
        formOnDismiss = nil
    }

    private func makeSUT(entries: [MoodEntry] = [], loadOutcome: LoadOutcome? = nil, emitsImmediately: Bool = true,
                         jar: (any MoodContainerView)? = nil) throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        repository = MockMoodRepository(entries: entries, loadOutcome: loadOutcome, emitsImmediately: emitsImmediately)
        viewModel = TodayViewModel(
            repository: repository,
            calendar: utc,
            now: { Fixtures.referenceDate },
            dayChanges: Empty().eraseToAnyPublisher()
        )
        sut = TodayViewController(
            viewModel: viewModel,
            container: jar ?? container,
            makeEntryForm: { [weak self] mode, onDismiss in
                self?.requestedModes.append(mode)
                self?.formOnDismiss = onDismiss
                return self?.makeForm(mode) ?? UIViewController()
            },
            haptics: SpyHaptics(),
            motion: motion,
            tilt: tilt,
            appearanceStore: appearance
        )
    }

    /// Puts the screen in a window, like the Log tab, and waits until it has appeared.
    private func showSUT() throws {
        // A window attached to the host app's scene, so UIKit sends the appearance callbacks.
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UINavigationController(rootViewController: sut)
        window.makeKeyAndVisible()
        self.window = window
        waitUntil { sut.viewIfLoaded?.window != nil && !container.placed.isEmpty }
    }

    /// Covers Today with another screen, which makes it disappear.
    private func hideSUT() {
        sut.navigationController?.pushViewController(UIViewController(), animated: false)
        waitUntil { sut.viewIfLoaded?.window == nil }
    }

    private func waitUntil(
        timeout: TimeInterval = 2, file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool
    ) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        if !condition() { XCTFail("timed out waiting for the condition after \(timeout) s", file: file, line: line) }
    }

    private func subviews(of view: UIView) -> [UIView] {
        view.subviews + view.subviews.flatMap { subviews(of: $0) }
    }

    private func element<T: UIView>(_ id: String, as type: T.Type = T.self) throws -> T {
        try XCTUnwrap(
            subviews(of: sut.view).first { $0.accessibilityIdentifier == id } as? T, "no \(T.self) with id \(id)"
        )
    }

    private func moodButtons() -> [UIButton] {
        subviews(of: sut.view).compactMap { $0 as? UIButton }
            .filter { $0.accessibilityIdentifier?.hasPrefix("today.mood.") == true }
    }

    // MARK: - Tests

    func testPickerDisabledWhileLoading() throws {
        try makeSUT(emitsImmediately: false)
        sut.loadViewIfNeeded()

        XCTAssertEqual(moodButtons().count, 5)
        XCTAssertTrue(moodButtons().allSatisfy { !$0.isEnabled }, "no logging before the data is read")
        try element("today.mood.3", as: UIButton.self).sendActions(for: .touchUpInside)
        XCTAssertTrue(requestedModes.isEmpty)

        repository.finishLoading()

        XCTAssertTrue(moodButtons().allSatisfy(\.isEnabled))
    }

    func testSelectingMoodPresentsNewForm() throws {
        try makeSUT()
        try showSUT()

        try element("today.mood.4", as: UIButton.self).sendActions(for: .touchUpInside)

        XCTAssertEqual(requestedModes, [.new(.good)])
        waitUntil { sut.presentedViewController != nil }
        XCTAssertNotNil(sut.presentedViewController)
    }

    func testTappingLatestPresentsEditForm() throws {
        let older = Fixtures.entry(mood: .great).with(date: Fixtures.referenceDate.addingTimeInterval(-60))
        let latest = Fixtures.entry(mood: .bad)
        try makeSUT(entries: [older, latest])
        try showSUT()

        try element("today.latest", as: LatestEntryCardView.self).sendActions(for: .touchUpInside)

        XCTAssertEqual(requestedModes, [.edit(latest)])
        waitUntil { sut.presentedViewController != nil }
        XCTAssertNotNil(sut.presentedViewController)
    }

    func testTappingEmptyLatestCardDoesNothing() throws {
        try makeSUT()
        try showSUT()

        try element("today.latest", as: LatestEntryCardView.self).sendActions(for: .touchUpInside)

        XCTAssertTrue(requestedModes.isEmpty)
    }

    func testJarHiddenWhileFormIsPresented() throws {
        // A plain controller: Today must not depend on what the factory builds.
        try makeSUT()
        try showSUT()
        container.reset()

        try element("today.mood.5", as: UIButton.self).sendActions(for: .touchUpInside)
        let saved = Fixtures.entry(mood: .great)
        repository.send([saved])

        XCTAssertTrue(container.applied.isEmpty, "the drop must not play behind the sheet")

        let onDismiss = try XCTUnwrap(formOnDismiss, "Today passes a dismiss callback to the factory")
        onDismiss()

        XCTAssertEqual(container.applied.map(\.inserted), [[JarBall(id: saved.id, mood: .great)]])
    }

    func testFirstAppearancePlacesBallsWithoutDropping() throws {
        let entry = Fixtures.entry(mood: .okay)
        try makeSUT(entries: [entry])

        try showSUT()

        XCTAssertEqual(container.applied.map(\.isInitial), [true])
        XCTAssertEqual(container.placed, [[JarBall(id: entry.id, mood: .okay)]])
    }

    func testJarAccessibilityLabelIsCurrentEvenWhileHidden() throws {
        try makeSUT()
        sut.loadViewIfNeeded()   // never appears, so the jar gets no updates

        let older = Fixtures.entry(mood: .bad).with(date: Fixtures.referenceDate.addingTimeInterval(-60))
        repository.send([older, Fixtures.entry(mood: .great)])

        XCTAssertTrue(container.applied.isEmpty)
        XCTAssertEqual(container.accessibilityLabel, "Today, 2 entries: Bad, Great")
    }

    func testEntriesBeyondCapShownAsPlusN() throws {
        let entries = (0..<26).map { index in
            Fixtures.entry(mood: .good).with(date: Fixtures.referenceDate.addingTimeInterval(-Double(index)))
        }
        try makeSUT(entries: entries)
        sut.loadViewIfNeeded()

        let badge = try element("today.jar.more", as: UILabel.self)
        XCTAssertFalse(badge.isHidden)
        XCTAssertEqual(badge.text, "+2")
        XCTAssertEqual(container.accessibilityLabel?.hasSuffix("and 2 more"), true)
    }

    func testTiltStartsOnAppearAndStopsOnDisappear() throws {
        try makeSUT()
        try showSUT()

        XCTAssertTrue(tilt.isRunning)
        tilt.send(CGVector(dx: 0.3, dy: 0.9))
        XCTAssertEqual(container.tilts, [CGVector(dx: 0.3, dy: 0.9)])

        hideSUT()

        XCTAssertFalse(tilt.isRunning)
    }

    func testTiltPausesWhileTheFormCoversToday() throws {
        try makeSUT()
        try showSUT()
        XCTAssertTrue(tilt.isRunning)

        try element("today.mood.4", as: UIButton.self).sendActions(for: .touchUpInside)

        XCTAssertFalse(tilt.isRunning, "the jar is hidden under the sheet, so tilt must not run")
        let onDismiss = try XCTUnwrap(formOnDismiss, "Today passes a dismiss callback to the factory")
        waitUntil { sut.presentedViewController?.isBeingPresented == false }
        sut.dismiss(animated: false)
        waitUntil { sut.presentedViewController == nil }
        onDismiss()

        XCTAssertTrue(tilt.isRunning, "Today is visible again")
    }

    func testReduceMotionOffDoesNotStartTiltUnderTheForm() throws {
        motion = FixedMotionPreferences(reduceMotion: true)
        try makeSUT()
        try showSUT()
        try element("today.mood.2", as: UIButton.self).sendActions(for: .touchUpInside)
        waitUntil { sut.presentedViewController != nil }

        motion.reduceMotion = false

        XCTAssertFalse(tilt.isRunning, "the form still covers Today")
    }

    func testJarViewLabelKeepsHiddenCountAfterItIsShown() throws {
        // A real jar knows only its 24 balls; the screen's label must still say "and 2 more".
        let jar = JarView(frame: CGRect(x: 0, y: 0, width: 360, height: 340))
        let entries = (0..<26).map { index in
            Fixtures.entry(mood: .good).with(date: Fixtures.referenceDate.addingTimeInterval(-Double(index)))
        }
        try makeSUT(entries: entries, jar: jar)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UINavigationController(rootViewController: sut)
        window.makeKeyAndVisible()
        self.window = window
        waitUntil { jar.ballViews.count == 24 }

        XCTAssertEqual(jar.accessibilityLabel?.hasSuffix("and 2 more"), true)
        XCTAssertEqual(jar.accessibilityLabel?.hasPrefix("Today, 26 entries"), true)
    }

    func testTiltNotStartedWithReduceMotion() throws {
        motion = FixedMotionPreferences(reduceMotion: true)
        try makeSUT()
        try showSUT()

        XCTAssertFalse(tilt.isRunning)
        tilt.send(CGVector(dx: 0.3, dy: 0.9))
        XCTAssertTrue(container.tilts.isEmpty)
    }

    func testTiltStopsWhenReduceMotionTurnsOn() throws {
        try makeSUT()
        try showSUT()

        motion.reduceMotion = true

        XCTAssertFalse(tilt.isRunning)
    }

    func testReduceMotionChangeReachesTheJarWithAnEmptyUpdate() throws {
        try makeSUT()
        try showSUT()
        container.reset()

        motion.reduceMotion = true

        XCTAssertEqual(container.reduceMotionFlags, [true], "the jar must stop its shimmer at once")
        XCTAssertEqual(container.applied, [JarUpdate(inserted: [], removed: [], changed: [], isInitial: false)])
    }

    func testReduceMotionChangeKeepsTheStateLabelWhileUpdatesAreBuffered() throws {
        // A real jar relabels itself from its own balls on every apply; the state must win.
        let jar = JarView(frame: CGRect(x: 0, y: 0, width: 360, height: 340))
        try makeSUT(jar: jar)
        sut.loadViewIfNeeded()   // never appears, so the jar's updates stay buffered
        repository.send([Fixtures.entry(mood: .great)])
        XCTAssertEqual(jar.accessibilityLabel, "Today, 1 entry: Great")

        motion.reduceMotion = true

        XCTAssertEqual(jar.accessibilityLabel, "Today, 1 entry: Great")
    }

    // MARK: - Narrow windows

    func testJarFitsA320PointWideWindowLikeSlideOver() throws {
        // iPad Slide Over is 320 pt wide; the jar must shrink instead of breaking a required constraint.
        let jar = JarView()
        try makeSUT(jar: jar)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 320, height: 640)
        window.rootViewController = UINavigationController(rootViewController: sut)
        window.makeKeyAndVisible()
        self.window = window
        sut.view.layoutIfNeeded()

        let minimumWidth = jar.constraints.first { $0.firstAttribute == .width && $0.relation == .greaterThanOrEqual }
            ?? sut.view.allConstraints.first {
                $0.firstItem === jar && $0.firstAttribute == .width && $0.relation == .greaterThanOrEqual
            }
        XCTAssertNotEqual(minimumWidth?.priority, .required, "a required 320 pt minimum cannot fit inside the margins")
        XCTAssertFalse(sut.view.hasAmbiguousLayout)
        XCTAssertFalse(jar.hasAmbiguousLayout)
        XCTAssertGreaterThan(jar.bounds.width, 0)
        XCTAssertLessThanOrEqual(jar.convert(jar.bounds, to: sut.view).maxX, sut.view.bounds.width - Theme.spacing + 0.5)
    }

    // MARK: - Recovery notice

    private static let recovered = LoadOutcome.recoveredFromCorruptFile(backup: URL(fileURLWithPath: "/tmp/backup.json"))

    func testRecoveredJournalShowsNoticeAlert() throws {
        try makeSUT(loadOutcome: Self.recovered)
        try showSUT()

        waitUntil { sut.presentedViewController is UIAlertController }
        let alert = try XCTUnwrap(sut.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.preferredStyle, .alert)
        XCTAssertEqual(alert.message, "Your journal couldn't be read, so it was moved to a backup and a new one was started.")
        XCTAssertEqual(alert.actions.map(\.title), ["OK"])
    }

    func testAcknowledgingNoticeDismissesItInViewModel() throws {
        try makeSUT(loadOutcome: Self.recovered)
        try showSUT()
        waitUntil { sut.presentedViewController is UIAlertController }

        sut.acknowledgeNotice()

        XCTAssertNil(viewModel.state.notice)
    }

    func testNoticeIsShownOnlyOnce() throws {
        try makeSUT(loadOutcome: Self.recovered)
        try showSUT()
        waitUntil { sut.presentedViewController is UIAlertController }
        sut.acknowledgeNotice()
        sut.dismiss(animated: false)
        waitUntil { sut.presentedViewController == nil }

        repository.send([Fixtures.entry(mood: .good)])
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        XCTAssertNil(sut.presentedViewController, "the notice must not come back")
    }

    func testNoNoticeAfterNormalLoad() throws {
        try makeSUT()
        try showSUT()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        XCTAssertNil(sut.presentedViewController)
    }

    // MARK: - Appearance menu

    private func appearanceActions() throws -> [UIAction] {
        let item = try XCTUnwrap(sut.navigationItem.rightBarButtonItems?.first { $0.accessibilityIdentifier == "today.appearance" })
        return try XCTUnwrap(item.menu?.children as? [UIAction])
    }

    func testAppearanceButtonExistsWithIdAndLabel() throws {
        try makeSUT()
        sut.loadViewIfNeeded()

        let item = try XCTUnwrap(sut.navigationItem.rightBarButtonItems?.first { $0.accessibilityIdentifier == "today.appearance" })
        XCTAssertEqual(item.accessibilityLabel, "Appearance")
        XCTAssertNotNil(item.image)
    }

    func testAppearanceMenuListsThreeModesWithCurrentOn() throws {
        try makeSUT()
        sut.loadViewIfNeeded()

        let actions = try appearanceActions()

        XCTAssertEqual(actions.map(\.title), ["System", "Light", "Dark"])
        XCTAssertEqual(actions.map(\.state), [.on, .off, .off])
    }

    func testChoosingDarkInTheMenuSetsTheStoreAndMovesTheCheckmark() throws {
        try makeSUT()
        sut.loadViewIfNeeded()

        let dark = try XCTUnwrap(appearanceActions().first { $0.title == "Dark" })
        dark.performWithSender(nil, target: nil)

        XCTAssertEqual(appearance.mode, .dark)
        XCTAssertEqual(try appearanceActions().map(\.state), [.off, .off, .on])
    }

    func testMenuFollowsChangesMadeElsewhere() throws {
        try makeSUT()
        sut.loadViewIfNeeded()

        appearance.mode = .light

        XCTAssertEqual(try appearanceActions().map(\.state), [.off, .on, .off])
    }

    func testMenuShowsStoredModeOnLaunch() throws {
        appearance = InMemoryAppearanceStore(mode: .dark)
        try makeSUT()
        sut.loadViewIfNeeded()

        XCTAssertEqual(try appearanceActions().map(\.state), [.off, .off, .on])
    }

    func testViewControllerIsDeallocated() {
        let repository = MockMoodRepository(entries: [Fixtures.entry()])
        assertDeallocated({
            TodayViewController(
                viewModel: TodayViewModel(repository: repository, dayChanges: Empty().eraseToAnyPublisher()),
                container: SpyContainer(),
                makeEntryForm: { _, _ in UIViewController() },
                haptics: SpyHaptics(),
                motion: FixedMotionPreferences(reduceMotion: false),
                tilt: FakeTiltProvider(),
                appearanceStore: InMemoryAppearanceStore()
            )
        }) { controller in
            controller.loadViewIfNeeded()
            repository.send([])
        }
    }
}

private extension MoodEntry {
    func with(date: Date) -> MoodEntry {
        MoodEntry(id: id, date: date, mood: mood, tags: tags, note: note)
    }
}

private extension UIView {
    /// Constraints installed on this view and all its descendants.
    var allConstraints: [NSLayoutConstraint] {
        constraints + subviews.flatMap(\.allConstraints)
    }
}
