import Combine
import UIKit

/// The in-app appearance choice. `system` follows the device setting (the default).
nonisolated enum AppearanceMode: String, CaseIterable {
    case system, light, dark

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var userInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Where the appearance choice lives. `changes` emits every new value (not the current one).
protocol AppearanceStore: AnyObject {
    var mode: AppearanceMode { get set }
    var changes: AnyPublisher<AppearanceMode, Never> { get }
}

/// Keeps the choice in `UserDefaults`; a missing or unknown value reads as `.system`.
/// `nonisolated` on purpose: Xcode 26.3 (CI) crashes when releasing this MainActor class in tests
/// ("pointer being freed was not allocated") — same toolchain bug and fix as `NoWeatherProvider`
/// (team ADR 006). It is only used from the main thread.
nonisolated final class UserDefaultsAppearanceStore: AppearanceStore {
    private let defaults: UserDefaults
    private let key: String
    private let subject = PassthroughSubject<AppearanceMode, Never>()

    init(defaults: UserDefaults = .standard, key: String = "appearanceMode") {
        self.defaults = defaults
        self.key = key
    }

    deinit { Lifecycle.logDeinit(self) }

    var mode: AppearanceMode {
        get { defaults.string(forKey: key).flatMap(AppearanceMode.init(rawValue:)) ?? .system }
        set {
            defaults.set(newValue.rawValue, forKey: key)
            subject.send(newValue)
        }
    }

    var changes: AnyPublisher<AppearanceMode, Never> {
        subject.eraseToAnyPublisher()
    }
}
