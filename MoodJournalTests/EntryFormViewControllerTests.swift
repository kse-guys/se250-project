import Combine
import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class EntryFormViewControllerTests: XCTestCase {
    private var repository: MockMoodRepository!
    private var weather: FakeWeatherProvider!
    private var haptics: SpyHaptics!
    private var motion: FixedMotionPreferences!
    private var viewModel: LogMoodViewModel!
    private var sut: EntryFormViewController!

    override func setUpWithError() throws {
        repository = MockMoodRepository()
        weather = FakeWeatherProvider()
        haptics = SpyHaptics()
        motion = FixedMotionPreferences(reduceMotion: true)
        makeSUT(mode: .new(nil))
    }

    override func tearDownWithError() throws {
        sut = nil
        viewModel = nil
        repository = nil
        weather = nil
        haptics = nil
        motion = nil
    }

    private func makeSUT(mode: EntryFormMode) {
        viewModel = LogMoodViewModel(
            mode: mode, repository: repository, weatherProvider: weather, now: { Fixtures.referenceDate }
        )
        sut = EntryFormViewController(viewModel: viewModel, haptics: haptics, motion: motion)
        sut.loadViewIfNeeded()
    }

    // MARK: - Helpers

    private func subviews(of view: UIView) -> [UIView] {
        view.subviews + view.subviews.flatMap { subviews(of: $0) }
    }

    private func element<T: UIView>(_ id: String, as type: T.Type = T.self) throws -> T {
        try XCTUnwrap(
            subviews(of: sut.view).first { $0.accessibilityIdentifier == id } as? T, "no \(T.self) with id \(id)"
        )
    }

    private var saveItem: UIBarButtonItem? { sut.navigationItem.rightBarButtonItem }

    /// Spins the main run loop until `condition` holds, so UIKit can finish a presentation.
    private func waitUntil(
        timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool
    ) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        if !condition() { XCTFail("timed out waiting for the condition after \(timeout) s", file: file, line: line) }
    }

    // MARK: - Tests

    func testSaveButtonReflectsCanSave() throws {
        let save = try XCTUnwrap(saveItem)
        XCTAssertFalse(save.isEnabled, "no mood picked yet")

        try element("form.mood.4", as: UIButton.self).sendActions(for: .touchUpInside)

        XCTAssertTrue(try XCTUnwrap(saveItem).isEnabled)
    }

    func testTitleForNewAndEdit() {
        XCTAssertEqual(sut.navigationItem.title, "New entry")

        makeSUT(mode: .edit(Fixtures.entry(mood: .bad)))

        XCTAssertEqual(sut.navigationItem.title, "Edit entry")
    }

    func testTypingUpdatesViewModelNote() throws {
        let note = try element("form.note", as: UITextView.self)

        note.text = "Long walk"
        sut.textViewDidChange(note)

        XCTAssertEqual(viewModel.state.note, "Long walk")
    }

    func testModalInPresentationFollowsHasChanges() {
        XCTAssertFalse(sut.isModalInPresentation)

        viewModel.toggleTag(.work)
        XCTAssertTrue(sut.isModalInPresentation)

        viewModel.toggleTag(.work)
        XCTAssertFalse(sut.isModalInPresentation)
    }

    func testSwipeDownIsBlockedWhileSavingAnUnchangedNewEntry() throws {
        // Opened from a Today mood tap: the mood is preset, so nothing counts as a change yet.
        makeSUT(mode: .new(.good))
        let window = UIWindow(frame: UIScreen.main.bounds)
        let host = UIViewController()
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let navigation = UINavigationController(rootViewController: sut)
        host.present(navigation, animated: false)
        waitUntil { sut.presentingViewController != nil }
        weather.pending = PassthroughSubject()
        XCTAssertFalse(viewModel.state.hasChanges)

        viewModel.save()

        XCTAssertTrue(sut.isModalInPresentation, "a swipe must not tear the form down before the entry is written")
        sut.presentationControllerDidAttemptToDismiss(try XCTUnwrap(navigation.presentationController))
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertNil(sut.presentedViewController, "a swipe while saving asks nothing")
        host.dismiss(animated: false)
    }

    func testSuccessfulSavePlaysSuccessHaptic() {
        var dismissals = 0
        sut.onDismiss = { dismissals += 1 }
        viewModel.selectMood(.great)

        viewModel.save()

        XCTAssertEqual(haptics.events.last, .success)
        XCTAssertEqual(repository.added.map(\.mood), [.great])
        XCTAssertEqual(dismissals, 1)
    }

    func testSavingShowsActivityIndicatorInsteadOfSave() {
        weather.pending = PassthroughSubject()
        viewModel.selectMood(.good)

        viewModel.save()

        XCTAssertTrue(saveItem?.customView is UIActivityIndicatorView)
        XCTAssertNotEqual(saveItem?.accessibilityIdentifier, "form.save")
    }

    func testErrorLabelShowsMessage() throws {
        repository.nextResult = .failure(.writeFailed("disk full"))
        viewModel.selectMood(.okay)

        viewModel.save()

        let label = try element("form.error", as: UILabel.self)
        XCTAssertEqual(label.text, RepositoryError.writeFailed("disk full").errorDescription)
        XCTAssertFalse(label.isHidden || label.superview?.isHidden == true)
    }

    func testErrorDismissButtonClearsError() throws {
        repository.nextResult = .failure(.writeFailed("disk full"))
        viewModel.selectMood(.okay)
        viewModel.save()

        let dismiss = try XCTUnwrap(
            subviews(of: sut.view).compactMap { $0 as? UIButton }.first { $0.configuration?.title == "Dismiss" }
        )
        dismiss.sendActions(for: .touchUpInside)

        XCTAssertNil(viewModel.state.errorMessage)
        XCTAssertTrue(try element("form.error", as: UILabel.self).superview?.isHidden == true)
    }

    func testIdentifiersPresent() throws {
        XCTAssertEqual(sut.navigationItem.leftBarButtonItem?.accessibilityIdentifier, "form.cancel")
        XCTAssertEqual(saveItem?.accessibilityIdentifier, "form.save")
        for level in 1...5 { _ = try element("form.mood.\(level)", as: UIButton.self) }
        for tag in MoodTag.allCases { _ = try element("form.tag.\(tag.rawValue)", as: UIButton.self) }
        _ = try element("form.note", as: UITextView.self)
        _ = try element("form.error", as: UILabel.self)
    }

    func testHeroShowsSelectedMood() throws {
        viewModel.selectMood(.bad)

        let labels = subviews(of: sut.view).compactMap { $0 as? UILabel }.filter { !$0.isHidden }
        XCTAssertTrue(labels.contains { $0.text == "Bad" && $0.font.pointSize > 20 }, "large hero title")
        let ball = try XCTUnwrap(subviews(of: sut.view).compactMap { $0 as? MoodBallView }
            .first { $0.intrinsicContentSize.width == MoodBallView.Size.large.diameter })
        XCTAssertEqual(ball.mood, .bad)
        XCTAssertFalse(ball.isHidden)
    }

    func testViewDidAppearAsksForWeatherPermission() {
        sut.beginAppearanceTransition(true, animated: false)
        sut.endAppearanceTransition()

        XCTAssertEqual(weather.requestCount, 1)
    }

    func testCancelWithoutChangesDismissesOnce() throws {
        var dismissals = 0
        sut.onDismiss = { dismissals += 1 }

        let cancel = try XCTUnwrap(sut.navigationItem.leftBarButtonItem)
        cancel.primaryAction?.performWithSender(nil, target: nil)

        XCTAssertEqual(dismissals, 1)
    }

    func testDiscardConfirmationOffersDiscardAndKeepEditing() {
        let alert = sut.makeDiscardConfirmation()

        XCTAssertEqual(alert.preferredStyle, .actionSheet)
        XCTAssertNil(alert.title)
        XCTAssertEqual(alert.message, "You have unsaved changes.")
        XCTAssertEqual(alert.actions.map(\.title), ["Discard Changes", "Keep Editing"])
        XCTAssertEqual(alert.actions.map(\.style), [.destructive, .cancel])
        XCTAssertNotNil(alert.popoverPresentationController?.sourceView, "iPad needs an anchor")
    }

    func testConfirmDiscardDismissesOnce() {
        var dismissals = 0
        sut.onDismiss = { dismissals += 1 }
        viewModel.toggleTag(.sport)

        sut.confirmDiscard()
        sut.confirmDiscard()

        XCTAssertEqual(dismissals, 1)
        XCTAssertTrue(repository.added.isEmpty)
    }

    func testCancelWithChangesAsksBeforeDiscarding() throws {
        let window = UIWindow(frame: UIScreen.main.bounds)
        let host = UIViewController()
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let navigation = UINavigationController(rootViewController: sut)
        host.present(navigation, animated: false)
        waitUntil { sut.presentingViewController != nil }
        var dismissals = 0
        sut.onDismiss = { dismissals += 1 }
        viewModel.toggleTag(.friends)

        try XCTUnwrap(sut.navigationItem.leftBarButtonItem).primaryAction?.performWithSender(nil, target: nil)
        waitUntil { sut.presentedViewController != nil }

        let alert = try XCTUnwrap(sut.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.message, "You have unsaved changes.")
        XCTAssertEqual(dismissals, 0, "nothing is discarded until the user confirms")
        waitUntil { !alert.isBeingPresented }
        host.dismiss(animated: false)
    }

    func testCancelAndSwipeAreBlockedWhileSavingAndSaveClosesEverything() throws {
        let window = UIWindow(frame: UIScreen.main.bounds)
        let host = UIViewController()
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let navigation = UINavigationController(rootViewController: sut)
        host.present(navigation, animated: false)
        waitUntil { sut.presentingViewController != nil }
        var dismissals = 0
        sut.onDismiss = { dismissals += 1 }
        let pending = PassthroughSubject<WeatherSnapshot?, Never>()
        weather.pending = pending
        viewModel.selectMood(.good)
        viewModel.toggleTag(.work)

        viewModel.save()

        XCTAssertEqual(sut.navigationItem.leftBarButtonItem?.isEnabled, false, "Cancel is disabled while saving")
        sut.presentationControllerDidAttemptToDismiss(try XCTUnwrap(navigation.presentationController))
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertNil(sut.presentedViewController, "a swipe while saving asks nothing")

        pending.send(nil)
        waitUntil(timeout: 2) { dismissals > 0 && host.presentedViewController == nil }

        XCTAssertEqual(dismissals, 1)
        XCTAssertNil(host.presentedViewController, "the sheet is gone")
    }

    func testSwipeDownDismissalFiresOnDismissOnce() {
        var dismissals = 0
        sut.onDismiss = { dismissals += 1 }
        let navigation = UINavigationController(rootViewController: sut)
        let presentation = UIPresentationController(presentedViewController: navigation, presenting: nil)

        sut.presentationControllerDidDismiss(presentation)
        sut.presentationControllerDidDismiss(presentation)

        XCTAssertEqual(dismissals, 1)
    }

    func testFactoryBuildsNavigationControllerWithForm() throws {
        let factory = EntryForm.makeFactory(repository: repository, weatherProvider: weather, motion: motion)

        let navigation = try XCTUnwrap(factory(.new(.good), {}) as? UINavigationController)

        let form = try XCTUnwrap(navigation.viewControllers.first as? EntryFormViewController)
        XCTAssertEqual(navigation.modalPresentationStyle, .pageSheet)
        XCTAssertEqual(navigation.sheetPresentationController?.detents.map(\.identifier), [.large])
        XCTAssertEqual(navigation.sheetPresentationController?.prefersGrabberVisible, true)
        XCTAssertTrue(navigation.presentationController?.delegate === form)
    }

    func testFactoryWiresDismissCallbackIntoForm() throws {
        var dismissals = 0
        let factory = EntryForm.makeFactory(repository: repository, weatherProvider: weather, motion: motion)
        let navigation = try XCTUnwrap(factory(.new(.good), { dismissals += 1 }) as? UINavigationController)
        let form = try XCTUnwrap(navigation.viewControllers.first as? EntryFormViewController)

        form.presentationControllerDidDismiss(try XCTUnwrap(navigation.presentationController))

        XCTAssertEqual(dismissals, 1, "the caller's callback runs when the form is dismissed")
    }

    func testFormIsDeallocatedAfterDismissal() {
        weak var weakViewModel: LogMoodViewModel?
        let repository = repository!, weather = weather!, haptics = haptics!, motion = motion!
        sut = nil
        viewModel = nil

        assertDeallocated({ () -> EntryFormViewController in
            let viewModel = LogMoodViewModel(mode: .new(.good), repository: repository, weatherProvider: weather)
            weakViewModel = viewModel
            return EntryFormViewController(viewModel: viewModel, haptics: haptics, motion: motion)
        }, after: { form in
            form.loadViewIfNeeded()
            form.beginAppearanceTransition(true, animated: false)
            form.endAppearanceTransition()
            form.textViewDidChange(UITextView())
            form.makeDiscardConfirmation().actions.forEach { _ = $0.title }
            form.navigationItem.rightBarButtonItem?.primaryAction?.performWithSender(nil, target: nil)
        })

        XCTAssertNil(weakViewModel, "LogMoodViewModel was not deallocated with its form")
    }

    func testFactoryFormIsDeallocated() {
        let repository = repository!, weather = weather!, motion = motion!
        weak var weakView: UIView?
        assertDeallocated({
            EntryForm.makeFactory(repository: repository, weatherProvider: weather, motion: motion)(.new(nil), {})
        }, after: { navigation in
            navigation.loadViewIfNeeded()
            let form = (navigation as? UINavigationController)?.viewControllers.first
            form?.loadViewIfNeeded()
            weakView = form?.view
        })

        XCTAssertNil(weakView, "form view was not deallocated with its navigation controller")
    }
}
