import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class AppTabBarControllerTests: XCTestCase {
    private var window: UIWindow?

    override func tearDownWithError() throws {
        window?.isHidden = true
        window = nil
    }

    func testRecoveryNoticeAppearsOnceAcrossTabsAndAppShells() throws {
        let repository = MockMoodRepository(
            loadOutcome: .recoveredFromCorruptFile(backup: URL(fileURLWithPath: "/tmp/backup.json")),
            emitsImmediately: false
        )
        let app = MoodJournalApp()
        let firstShell = try showShell(repository, claim: app.claimRecoveryNotice)
        XCTAssertNil(firstShell.presentedViewController)

        firstShell.selectedIndex = 1
        repository.finishLoading()
        let presented = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in firstShell.presentedViewController is UIAlertController },
            object: nil
        )
        wait(for: [presented], timeout: 2)
        let alert = try XCTUnwrap(firstShell.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.title, "Journal Restored")
        XCTAssertEqual(alert.actions.map(\.title), ["OK"])
        let dismissed = expectation(description: "Recovery alert dismissed")
        firstShell.dismiss(animated: false) { dismissed.fulfill() }
        wait(for: [dismissed], timeout: 2)
        firstShell.selectedIndex = 0
        repository.send([Fixtures.entry()])
        XCTAssertNil(firstShell.presentedViewController)

        let secondShell = try showShell(repository, claim: app.claimRecoveryNotice)
        XCTAssertNil(secondShell.presentedViewController)
    }

    func testSuccessfulLoadAndReadErrorDoNotClaimRecoveryNotice() throws {
        for outcome in [LoadOutcome.loaded(count: 0), .readFailed("unreadable")] {
            let shell = try showShell(MockMoodRepository(loadOutcome: outcome)) {
                XCTFail("Only successful recovery should claim the notice")
                return true
            }
            XCTAssertNil(shell.presentedViewController)
        }
    }

    private func showShell(
        _ repository: MockMoodRepository, claim: @escaping () -> Bool
    ) throws -> AppTabBarController {
        let shell = AppTabBarController(repository: repository, claimRecoveryNotice: claim)
        shell.viewControllers = [UIViewController(), UIViewController()]
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window?.isHidden = true
        let window = UIWindow(windowScene: scene)
        self.window = window
        window.rootViewController = shell
        window.makeKeyAndVisible()
        return shell
    }
}
