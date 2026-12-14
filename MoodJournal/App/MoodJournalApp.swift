import UIKit
import UserNotifications

@main
final class MoodJournalApp: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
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
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        notification.request.identifier == UserNotificationScheduler.identifier ? [.banner, .list, .sound] : []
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
