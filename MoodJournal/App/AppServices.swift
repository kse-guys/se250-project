import Foundation

/// The app's long-lived services, created **once per app process** and shared by every
/// window. Two windows with their own `FileMoodRepository` would overwrite each other's
/// saves, and applying the launch flags twice would reset or reseed a live store.
struct AppServices {
    let repository: MoodRepository
    let weatherProvider: CurrentWeatherProviding

    /// Applies the launch flags to the store, then creates the services.
    static func make(
        environment: AppEnvironment = AppEnvironment(),
        directory: URL = FileMoodRepository.defaultDirectory
    ) -> AppServices {
        do {
            try environment.prepareStore(in: directory, makeDemoEntries: { PresentationDemoData.makeEntries() })
        } catch {
            assertionFailure("Could not apply launch flags: \(error)")
        }
        return AppServices(
            repository: FileMoodRepository(directory: directory),
            weatherProvider: environment.makeWeatherProvider()
        )
    }
}
