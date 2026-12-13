import Combine
import Foundation

struct TodayState: Equatable {
    enum Phase: Equatable {
        case loading
        case ready
        case readFailed(message: String)
    }

    var phase: Phase
    /// Today's entries, oldest first (drop order), capped to the newest `TodayViewModel.jarCapacity`.
    var balls: [JarBall]
    /// Entries of today beyond the cap, shown as "+N".
    var hiddenCount: Int
    /// The newest entry of today.
    var latest: MoodEntry?
    /// `false` while loading and after a failed read.
    var canLog: Bool
    /// A one-time message after the journal was recovered from a corrupt file; nil once dismissed.
    var notice: String?
}

/// State of the Today screen and the stream of jar changes (design 5.1 and 5.3, ADR 005).
///
/// `state` is always current. Only `jarUpdates` is deferred while the jar is not visible:
/// updates are merged and emitted once when the jar becomes visible again.
final class TodayViewModel {
    static let jarCapacity = 24
    static let recoveredNotice =
        "Your journal couldn't be read, so it was moved to a backup and a new one was started."

    @Published private(set) var state = TodayState(
        phase: .loading, balls: [], hiddenCount: 0, latest: nil, canLog: false, notice: nil
    )
    let jarUpdates: AnyPublisher<JarUpdate, Never>

    private let calendar: Calendar
    private let now: () -> Date
    private let updatesSubject = PassthroughSubject<JarUpdate, Never>()
    private var entries: [MoodEntry] = []
    private var loadOutcome: LoadOutcome?
    private var lastBalls: [JarBall]?
    private var pending = JarUpdate.none
    private var isJarVisible = false
    private var isNoticeDismissed = false
    private var cancellables = Set<AnyCancellable>()

    init(
        repository: MoodRepository,
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init,
        dayChanges: AnyPublisher<Void, Never>
    ) {
        self.calendar = calendar
        self.now = now
        jarUpdates = updatesSubject.eraseToAnyPublisher()

        // No receive(on:) here: the repository already delivers on the main queue (ADR 004).
        Publishers.CombineLatest(repository.entriesPublisher, repository.loadOutcomePublisher)
            .sink { [weak self] entries, outcome in
                self?.entries = entries
                self?.loadOutcome = outcome
                self?.recompute()
            }
            .store(in: &cancellables)

        dayChanges
            .sink { [weak self] in
                guard let self else { return }
                lastBalls = nil // force an `isInitial` update even if the balls are the same
                recompute()
            }
            .store(in: &cancellables)
    }

    deinit { Lifecycle.logDeinit(self) }

    func setJarVisible(_ visible: Bool) {
        guard visible != isJarVisible else { return }
        isJarVisible = visible
        guard visible else { return }
        let update = pending
        pending = .none
        if !update.isEmpty { updatesSubject.send(update) }
    }

    /// The user has read the recovery notice; it does not come back.
    func dismissNotice() {
        isNoticeDismissed = true
        state.notice = nil
    }

    private func recompute() {
        let date = now()   // one "today" for the whole pass, even if the clock ticks past midnight
        let today = entries.sortedNewestFirst().filter { calendar.isDate($0.date, inSameDayAs: date) }
        let capped = today.prefix(Self.jarCapacity)
        let balls = capped.reversed().map { JarBall(id: $0.id, mood: $0.mood) }

        let phase: TodayState.Phase
        if case .readFailed(let message) = loadOutcome {
            phase = .readFailed(message: RepositoryError.readFailed(message).errorDescription!)
        } else {
            phase = .ready
        }
        var notice: String?
        if case .recoveredFromCorruptFile = loadOutcome, !isNoticeDismissed {
            notice = Self.recoveredNotice
        }
        state = TodayState(
            phase: phase,
            balls: balls,
            hiddenCount: today.count - capped.count,
            latest: today.first,
            canLog: phase == .ready,
            notice: notice
        )

        let update = JarDiff.make(old: lastBalls, new: balls)
        lastBalls = balls
        if isJarVisible {
            if !update.isEmpty { updatesSubject.send(update) }
        } else {
            pending = pending.merged(with: update)
        }
    }
}
