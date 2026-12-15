import Foundation

/// Reads the launch arguments used by the demo and the UI tests (pattern from HW4's
/// `AppEnvironment`; ADR 005 §6).
///
/// - `-resetData`: start from an empty store. Only when passed, never just because the app relaunched.
/// - `-seedDemoData`: replace the store with about 45 days of demo entries.
/// - `-disableWeather`: never ask for location or call the weather API (UI tests; ADR 007).
///
/// The first two are applied to the file **before** the repository is created, because the
/// repository reads the file in its `init` (ADR 004).
nonisolated struct AppEnvironment: Equatable {
    static let resetDataArgument = "-resetData"
    static let seedDemoDataArgument = "-seedDemoData"
    static let disableWeatherArgument = "-disableWeather"

    let shouldResetData: Bool
    let shouldSeedDemoData: Bool
    let shouldDisableWeather: Bool

    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        shouldResetData = arguments.contains(Self.resetDataArgument)
        shouldSeedDemoData = arguments.contains(Self.seedDemoDataArgument)
        shouldDisableWeather = arguments.contains(Self.disableWeatherArgument)
    }

    /// The weather source for the Log view model: real, or off when `-disableWeather` is passed.
    @MainActor
    func makeWeatherProvider() -> CurrentWeatherProviding {
        if shouldDisableWeather { return NoWeatherProvider() }
        return CurrentWeatherProvider(location: CoreLocationProvider(), weather: OpenMeteoWeatherService())
    }

    /// Applies the flags to the store in `directory`: reset first, then seed.
    func prepareStore(
        in directory: URL,
        makeDemoEntries: () -> [MoodEntry] = { DemoDataSeeder.makeEntries() }
    ) throws {
        if shouldResetData {
            try FileMoodRepository.removeStore(in: directory)
        }
        if shouldSeedDemoData {
            try FileMoodRepository.writeStore(makeDemoEntries(), in: directory)
        }
    }
}
