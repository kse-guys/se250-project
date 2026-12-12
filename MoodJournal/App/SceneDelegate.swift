import UIKit

/// Composition root. Temporary shell created by Member 1 so the team can start;
/// Member 4 owns the real tab bar, `AppDependencies` and screen wiring.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    /// The app's single repository, created after the launch flags were applied to the file.
    /// Member 4: pass it into each screen's view model through `AppDependencies`.
    private(set) var repository: MoodRepository?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let directory = FileMoodRepository.defaultDirectory
        do {
            try AppEnvironment().prepareStore(in: directory)
        } catch {
            assertionFailure("Could not apply launch flags: \(error)")
        }
        repository = FileMoodRepository(directory: directory)

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = Self.makeTabBarController()
        window.makeKeyAndVisible()
        self.window = window
    }

    private static func makeTabBarController() -> UITabBarController {
        let tabs: [(title: String, symbol: String, id: String)] = [
            ("Log", "square.and.pencil", "nav.log"),
            ("History", "list.bullet", "nav.history"),
            ("Insights", "chart.bar", "nav.insights")
        ]
        let tabBarController = UITabBarController()
        tabBarController.viewControllers = tabs.map { tab in
            let navigation = UINavigationController(rootViewController: PlaceholderViewController(title: tab.title))
            navigation.tabBarItem = UITabBarItem(title: tab.title, image: UIImage(systemName: tab.symbol), selectedImage: nil)
            navigation.tabBarItem.accessibilityIdentifier = tab.id
            return navigation
        }
        return tabBarController
    }
}
