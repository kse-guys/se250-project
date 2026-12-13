import Combine
import Foundation

struct EntryFormState: Equatable {
    var mood: MoodLevel?
    var tags: Set<MoodTag>
    var note: String
    var isSaving: Bool
    /// `RepositoryError.errorDescription` of the last failed save.
    var errorMessage: String?
    var canSave: Bool
    /// Drives the discard confirmation.
    var hasChanges: Bool
    var title: String
}

/// State of the entry form for a new or an edited entry (design 5.3, ADR 008).
final class LogMoodViewModel {
    static let noteLimit = 500

    @Published private(set) var state: EntryFormState
    let didFinish: AnyPublisher<Void, Never>

    private let mode: EntryFormMode
    private let repository: MoodRepository
    private let weatherProvider: CurrentWeatherProviding
    private let now: () -> Date
    /// One id per form, so a retry or a double tap can never create two entries (ADR 004 rule 6).
    private let draftID = UUID()
    private let finishedSubject = PassthroughSubject<Void, Never>()
    private var saveCancellable: AnyCancellable?

    init(
        mode: EntryFormMode,
        repository: MoodRepository,
        weatherProvider: CurrentWeatherProviding,
        now: @escaping () -> Date = Date.init
    ) {
        self.mode = mode
        self.repository = repository
        self.weatherProvider = weatherProvider
        self.now = now
        didFinish = finishedSubject.eraseToAnyPublisher()
        switch mode {
        case .new(let preselected):
            state = Self.makeState(mood: preselected, tags: [], note: "", isSaving: false, errorMessage: nil, mode: mode)
        case .edit(let entry):
            state = Self.makeState(
                mood: entry.mood, tags: entry.tags, note: entry.note, isSaving: false, errorMessage: nil, mode: mode
            )
        }
    }

    deinit { Lifecycle.logDeinit(self) }

    /// New mode only: the permission alert is answered before the first save (ADR 008).
    func onAppear() {
        guard case .new = mode else { return }
        weatherProvider.requestPermissionIfNeeded()
    }

    func selectMood(_ mood: MoodLevel) {
        update { $0.mood = mood }
    }

    func toggleTag(_ tag: MoodTag) {
        update {
            if $0.tags.contains(tag) { $0.tags.remove(tag) } else { $0.tags.insert(tag) }
        }
    }

    /// Keeps at most 500 `Character`s, so an emoji is never split.
    func updateNote(_ text: String) {
        update { $0.note = String(text.prefix(Self.noteLimit)) }
    }

    func dismissError() {
        update { $0.errorMessage = nil }
    }

    func save() {
        guard state.canSave, let mood = state.mood else { return }
        update {
            $0.isSaving = true
            $0.errorMessage = nil
        }
        let tags = state.tags
        let note = state.note.trimmingCharacters(in: .whitespacesAndNewlines)

        // No receive(on:) here: the repository and the weather provider already deliver on main.
        let action: AnyPublisher<Void, RepositoryError>
        switch mode {
        case .new:
            action = weatherProvider.currentWeather()
                .first()
                .setFailureType(to: RepositoryError.self)
                .flatMap { [weak self] weather -> AnyPublisher<Void, RepositoryError> in
                    guard let self else { return Empty().eraseToAnyPublisher() }
                    let entry = MoodEntry(
                        id: draftID, date: now(), mood: mood, tags: tags, note: note, weather: weather
                    )
                    return repository.add(entry)
                }
                .eraseToAnyPublisher()
        case .edit(let original):
            var entry = original
            entry.mood = mood
            entry.tags = tags
            entry.note = note
            action = repository.update(entry)
        }

        saveCancellable = action.sink(
            receiveCompletion: { [weak self] completion in
                guard let self else { return }
                if case .failure(let error) = completion {
                    update {
                        $0.isSaving = false
                        $0.errorMessage = error.errorDescription
                    }
                }
            },
            receiveValue: { [weak self] in
                self?.finishedSubject.send()
            }
        )
    }

    private func update(_ change: (inout EntryFormState) -> Void) {
        var next = state
        change(&next)
        state = Self.makeState(
            mood: next.mood, tags: next.tags, note: next.note,
            isSaving: next.isSaving, errorMessage: next.errorMessage, mode: mode
        )
    }

    private static func makeState(
        mood: MoodLevel?, tags: Set<MoodTag>, note: String,
        isSaving: Bool, errorMessage: String?, mode: EntryFormMode
    ) -> EntryFormState {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasChanges: Bool
        let title: String
        let isNew: Bool
        switch mode {
        case .new(let preselected):
            hasChanges = !tags.isEmpty || !trimmed.isEmpty || mood != preselected
            title = "New entry"
            isNew = true
        case .edit(let original):
            hasChanges = mood != original.mood || tags != original.tags
                || trimmed != original.note.trimmingCharacters(in: .whitespacesAndNewlines)
            title = "Edit entry"
            isNew = false
        }
        return EntryFormState(
            mood: mood, tags: tags, note: note, isSaving: isSaving, errorMessage: errorMessage,
            canSave: mood != nil && !isSaving && (isNew || hasChanges),
            hasChanges: hasChanges, title: title
        )
    }
}
