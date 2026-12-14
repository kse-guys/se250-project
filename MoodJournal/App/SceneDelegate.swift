import Combine
import CoreMotion
import UIKit

/// The composition root for each window.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private let motionManager = CMMotionManager()
    private let appearanceStore = UserDefaultsAppearanceStore()
    private var appearanceCancellable: AnyCancellable?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene,
              let app = UIApplication.shared.delegate as? MoodJournalApp else { return }

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = makeTabBarController(services: app.services) { [weak app] in
            app?.claimRecoveryNotice() ?? false
        }
        window.overrideUserInterfaceStyle = appearanceStore.mode.userInterfaceStyle
        appearanceCancellable = appearanceStore.changes
            .sink { [weak window] mode in window?.overrideUserInterfaceStyle = mode.userInterfaceStyle }
        window.makeKeyAndVisible()
        self.window = window
    }

    private func makeTabBarController(
        services: AppServices,
        claimRecoveryNotice: @escaping () -> Bool
    ) -> UITabBarController {
        let repository = services.repository
        let motion = SystemMotionPreferences()
        let makeEntryForm = EntryForm.makeFactory(
            repository: repository, weatherProvider: services.weatherProvider, motion: motion
        )
        let makeMoodWeather = MoodWeather.makeFactory(repository: repository, motion: motion)
        let dayChanges = NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
            .map { _ in () }
            .eraseToAnyPublisher()

        let tabBar = AppTabBarController(repository: repository, claimRecoveryNotice: claimRecoveryNotice)
        let haptics = UIKitHaptics(view: tabBar.view)
        let today = TodayViewController(
            viewModel: TodayViewModel(repository: repository, dayChanges: dayChanges),
            container: JarView(),
            makeEntryForm: makeEntryForm,
            haptics: haptics,
            motion: motion,
            tilt: CoreMotionTiltProvider(manager: motionManager),
            appearanceStore: appearanceStore
        )
        let insights = InsightsViewController(
            viewModel: InsightsViewModel(repository: repository, dayChanges: dayChanges),
            makeMoodWeather: makeMoodWeather
        )

        let history = HistoryViewController(
            viewModel: HistoryViewModel(repository: repository, dayChanges: dayChanges),
            calendarViewModel: MoodCalendarViewModel(repository: repository, dayChanges: dayChanges),
            makeEntryForm: makeEntryForm
        )
        let settings = SettingsViewController(
            viewModel: SettingsViewModel(repository: repository, scheduler: Self.makeNotificationScheduler()) {
                PresentationDemoData.makeEntries()
            },
            openURL: { UIApplication.shared.open($0) }
        )

        tabBar.viewControllers = [
            makeTab(today, title: "Log", symbol: "square.and.pencil", id: "nav.log", largeTitle: true),
            makeTab(history, title: "History", symbol: "list.bullet", id: "nav.history"),
            makeTab(insights, title: "Insights", symbol: "chart.bar", id: "nav.insights"),
            makeTab(settings, title: "Settings", symbol: "gearshape", id: "nav.settings", largeTitle: true)
        ]
        return tabBar
    }

    private static func makeNotificationScheduler() -> NotificationScheduler {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-uiTestNotifications"), index + 1 < arguments.count {
            switch arguments[index + 1] {
            case "granted": return StubNotificationScheduler(granted: true)
            case "denied": return StubNotificationScheduler(granted: false)
            default: break
            }
        }
        #endif
        return UserNotificationScheduler()
    }

    private func makeTab(
        _ root: UIViewController, title: String, symbol: String, id: String, largeTitle: Bool = false
    ) -> UINavigationController {
        let navigation = UINavigationController(rootViewController: root)
        navigation.navigationBar.prefersLargeTitles = largeTitle
        navigation.tabBarItem = UITabBarItem(title: title, image: UIImage(systemName: symbol), selectedImage: nil)
        navigation.tabBarItem.accessibilityIdentifier = id
        return navigation
    }
}
