import Combine
@testable import MoodJournal

/// Appearance store that keeps the mode in memory, for screens that only read and write it.
@MainActor
final class InMemoryAppearanceStore: AppearanceStore {
    private let subject: CurrentValueSubject<AppearanceMode, Never>

    init(mode: AppearanceMode = .system) {
        subject = CurrentValueSubject(mode)
    }

    var mode: AppearanceMode {
        get { subject.value }
        set { subject.send(newValue) }
    }

    var changes: AnyPublisher<AppearanceMode, Never> {
        subject.dropFirst().eraseToAnyPublisher()
    }
}
