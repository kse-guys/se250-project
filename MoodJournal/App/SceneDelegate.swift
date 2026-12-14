import Combine
import CoreMotion
import UIKit

/// Composition root. Temporary shell created by Member 1 so the team can start;
/// Member 4 owns the real tab bar, `AppDependencies` and screen wiring.
/// Member 2 wires the Log tab here (ADR 009).
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    /// One CMMotionManager per scene (Apple recommends one per app; iPhone runs a single scene, and a
    /// shared manager would let one iPad window stop tilt for another).
    private let motionManager = CMMotionManager()
    /// One appearance choice for the app; the window follows it (System by default).
    private let appearanceStore = UserDefaultsAppearanceStore()
    private var appearanceCancellable: AnyCancellable?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        // Shared by every window: services.repository for all screens, and
        // services.weatherProvider for LogMoodViewModel (Member 2, ADR 007).
        guard let services = (UIApplication.shared.delegate as? MoodJournalApp)?.services else { return }

        let motion = SystemMotionPreferences()
        let makeEntryForm = EntryForm.makeFactory(
            repository: services.repository,
            weatherProvider: services.weatherProvider,
            motion: motion
        )
        let makeMoodWeather = MoodWeather.makeFactory(repository: services.repository, motion: motion)

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = Self.makeTabBarController(
            services: services,
            makeEntryForm: makeEntryForm,
            makeMoodWeather: makeMoodWeather,
            motion: motion,
            motionManager: motionManager,
            appearanceStore: appearanceStore
        )
        window.overrideUserInterfaceStyle = appearanceStore.mode.userInterfaceStyle
        appearanceCancellable = appearanceStore.changes
            .sink { [weak window] mode in window?.overrideUserInterfaceStyle = mode.userInterfaceStyle }
        window.makeKeyAndVisible()
        self.window = window
    }

    static func makeTabBarController(
        services: AppServices,
        makeEntryForm: @escaping EntryFormFactory,
        makeMoodWeather: @escaping MoodWeatherFactory,
        motion: MotionPreferences,
        motionManager: CMMotionManager,
        appearanceStore: AppearanceStore
    ) -> UITabBarController {
        let tabs: [(title: String, symbol: String, id: String)] = [
            ("Log", "square.and.pencil", "nav.log"),
            ("History", "list.bullet", "nav.history"),
            ("Insights", "chart.bar", "nav.insights"),
            ("Settings", "gearshape", "nav.settings")
        ]
        let tabBarController = UITabBarController()
        // Haptics are presentation effects: tie them to the tab bar's view, which outlives every tab.
        let haptics = UIKitHaptics(view: tabBarController.view)
        let dayChanges = NotificationCenter.default
            .publisher(for: UIApplication.significantTimeChangeNotification)
            .map { _ in () }
            .eraseToAnyPublisher()
        tabBarController.viewControllers = tabs.map { tab in
            let root: UIViewController
            if tab.id == "nav.log" {
                root = makeToday(services: services, makeEntryForm: makeEntryForm,
                                 motion: motion, motionManager: motionManager, haptics: haptics,
                                 appearanceStore: appearanceStore, dayChanges: dayChanges)
            } else if tab.id == "nav.history" {
                // Member 3: History edits entries through the shared form factory (ADR 009).
                let viewModel = HistoryViewModel(repository: services.repository, dayChanges: dayChanges)
                let calendarViewModel = MoodCalendarViewModel(repository: services.repository, dayChanges: dayChanges)
                root = HistoryViewController(viewModel: viewModel, calendarViewModel: calendarViewModel,
                                             makeEntryForm: makeEntryForm)
            } else if tab.id == "nav.insights" {
                let viewModel = InsightsViewModel(repository: services.repository, dayChanges: dayChanges)
                root = InsightsViewController(viewModel: viewModel, makeMoodWeather: makeMoodWeather)
            } else {
                root = PlaceholderViewController(title: tab.title)
            }
            let navigation = UINavigationController(rootViewController: root)
            navigation.navigationBar.prefersLargeTitles = tab.id == "nav.log"
            navigation.tabBarItem = UITabBarItem(title: tab.title, image: UIImage(systemName: tab.symbol), selectedImage: nil)
            navigation.tabBarItem.accessibilityIdentifier = tab.id
            return navigation
        }
        return tabBarController
    }

    private static func makeToday(
        services: AppServices,
        makeEntryForm: @escaping EntryFormFactory,
        motion: MotionPreferences,
        motionManager: CMMotionManager,
        haptics: HapticsPlaying,
        appearanceStore: AppearanceStore,
        dayChanges: AnyPublisher<Void, Never>
    ) -> TodayViewController {
        let viewModel = TodayViewModel(repository: services.repository, dayChanges: dayChanges)
        return TodayViewController(
            viewModel: viewModel,
            container: JarView(),
            makeEntryForm: makeEntryForm,
            haptics: haptics,
            motion: motion,
            tilt: CoreMotionTiltProvider(manager: motionManager),
            appearanceStore: appearanceStore
        )
    }
}
