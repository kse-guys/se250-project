import UIKit

@main
final class MoodJournalApp: UIResponder, UIApplicationDelegate {
    /// Created on first use and then shared by every scene (see `AppServices`).
    private(set) lazy var services = AppServices.make()
    private var didShowRecoveryNotice = false

    func claimRecoveryNotice() -> Bool {
        guard !didShowRecoveryNotice else { return false }
        didShowRecoveryNotice = true
        return true
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}
