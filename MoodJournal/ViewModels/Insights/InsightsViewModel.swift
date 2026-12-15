import Combine
import Foundation

enum InsightsState: Equatable {
    case loading
    case empty
    case noRecentEntries
    case populated(MoodInsights)
    case readFailed(String)
}

final class InsightsViewModel {
    @Published private(set) var state: InsightsState = .loading

    private var subscription: AnyCancellable?

    init(
        repository: MoodRepository,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = Date.init,
        dayChanges: AnyPublisher<Void, Never>
    ) {
        // The repository and the app's significant-time-change notifications deliver on main.
        subscription = Publishers.CombineLatest3(
            repository.entriesPublisher,
            repository.loadOutcomePublisher,
            dayChanges.prepend(())
        )
        .sink { [weak self] entries, outcome, _ in
            guard let self else { return }
            let nextState: InsightsState
            if case .readFailed(let message) = outcome {
                let error = RepositoryError.readFailed(message)
                nextState = .readFailed(error.localizedDescription)
            } else {
                let date = now()
                if entries.contains(where: { $0.date <= date }) {
                    let insights = InsightsCalculator.calculate(entries, asOf: date, calendar: calendar)
                    nextState = insights.monthlyAverage == nil ? .noRecentEntries : .populated(insights)
                } else {
                    nextState = .empty
                }
            }
            if state != nextState { state = nextState }
        }
    }

    deinit { Lifecycle.logDeinit(self) }
}
