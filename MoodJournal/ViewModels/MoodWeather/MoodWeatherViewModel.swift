import Combine
import Foundation

struct MoodWeatherState: Equatable {
    /// Always one page per condition, in `MoodWeatherCalculator.order`.
    var pages: [WeatherSummary]
    var selectedIndex: Int
    var curve: [TemperaturePoint]
    /// "You feel best on clear days", or nil when no condition qualifies.
    var headline: String?
    /// No entry has weather.
    var isEmpty: Bool
    var isLoading: Bool
}

final class MoodWeatherViewModel {
    @Published private(set) var state: MoodWeatherState

    private var cancellable: AnyCancellable?
    private var hasReceivedEntries = false

    init(repository: MoodRepository) {
        state = MoodWeatherState(
            pages: MoodWeatherCalculator.summaries([]),
            selectedIndex: 0,
            curve: [],
            headline: nil,
            isEmpty: true,
            isLoading: true
        )
        cancellable = repository.entriesPublisher.sink { [weak self] entries in
            self?.apply(entries)
        }
    }

    deinit { Lifecycle.logDeinit(self) }

    func select(index: Int) {
        let last = MoodWeatherCalculator.order.count - 1
        state.selectedIndex = min(max(index, 0), last)
    }

    private func apply(_ entries: [MoodEntry]) {
        let pages = MoodWeatherCalculator.summaries(entries)
        let best = MoodWeatherCalculator.bestCondition(pages)

        var next = state
        next.pages = pages
        next.curve = MoodWeatherCalculator.temperatureCurve(entries)
        next.headline = best.map { "You feel best on \(MoodWeatherCalculator.adjective($0)) days" }
        next.isEmpty = !entries.contains { $0.weather != nil }
        next.isLoading = false
        if !hasReceivedEntries {
            hasReceivedEntries = true
            next.selectedIndex = Self.initialIndex(pages: pages, best: best)
        }
        state = next
    }

    private static func initialIndex(pages: [WeatherSummary], best: WeatherSnapshot.Condition?) -> Int {
        if let best, let index = MoodWeatherCalculator.order.firstIndex(of: best) { return index }
        return pages.firstIndex { $0.count > 0 } ?? 0
    }
}
