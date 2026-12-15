import XCTest
@testable import MoodJournal

@MainActor
final class SettingsViewControllerTests: XCTestCase {
    func testControllerDeallocatesWhileViewModelRemainsAlive() {
        let viewModel = SettingsViewModel(
            repository: MockMoodRepository(), scheduler: UserNotificationScheduler(), demoEntries: { [] }
        )
        assertDeallocated({ SettingsViewController(viewModel: viewModel, openURL: { _ in }) }) {
            $0.loadViewIfNeeded()
        }
    }
}
