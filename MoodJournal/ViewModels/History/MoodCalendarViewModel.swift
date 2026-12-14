import Combine
import Foundation

struct MoodCalendarState: Equatable {
    enum Content: Equatable {
        case loading
        case readFailed(String)
        case month(MoodCalendarMonth)
    }

    var content: Content = .loading
    /// Start of the selected day. In the current month it is today until the user picks another day.
    var selectedDay: Date?
    /// The selected day's entries, newest first.
    var selectedEntries: [MoodEntry] = []
    /// Months after the current one hold no entries, so the calendar stops there.
    var canShowNextMonth = false
}

/// State of History's calendar mode (Vika's ADR 003): one month of daily mood averages and the
/// entries of the selected day. No UIKit; the controller renders `state` and calls the actions.
final class MoodCalendarViewModel {
    @Published private(set) var state = MoodCalendarState()

    private let calendar: Calendar
    private let now: () -> Date
    /// Months from the current one: 0 is this month, -1 last month. Relative, so a new month
    /// starting at midnight moves "this month" along with it.
    private let monthOffset = CurrentValueSubject<Int, Never>(0)
    private let pickedDay = CurrentValueSubject<Date?, Never>(nil)
    private var subscription: AnyCancellable?

    init(
        repository: MoodRepository,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = Date.init,
        dayChanges: AnyPublisher<Void, Never>
    ) {
        self.calendar = calendar
        self.now = now
        // The repository and the significant-time-change notifications deliver on main.
        subscription = Publishers.CombineLatest4(
            repository.entriesPublisher,
            repository.loadOutcomePublisher,
            Publishers.CombineLatest(monthOffset, pickedDay),
            dayChanges.prepend(())
        )
        .sink { [weak self] entries, outcome, selection, _ in
            self?.apply(entries: entries, outcome: outcome, offset: selection.0, picked: selection.1)
        }
    }

    deinit { Lifecycle.logDeinit(self) }

    // MARK: - Actions

    func showPreviousMonth() {
        pickedDay.value = nil
        monthOffset.send(monthOffset.value - 1)
    }

    func showNextMonth() {
        guard monthOffset.value < 0 else { return }
        pickedDay.value = nil
        monthOffset.send(monthOffset.value + 1)
    }

    /// Selects a day of the shown month. Future days have nothing to show, so they are ignored.
    func select(_ day: Date) {
        let start = calendar.startOfDay(for: day)
        guard start <= calendar.startOfDay(for: now()) else { return }
        pickedDay.send(start)
    }

    // MARK: - Private

    private func apply(entries: [MoodEntry], outcome: LoadOutcome, offset: Int, picked: Date?) {
        var next = MoodCalendarState()
        next.canShowNextMonth = offset < 0
        if case .readFailed(let message) = outcome {
            next.content = .readFailed(RepositoryError.readFailed(message).localizedDescription)
        } else {
            let reference = now()
            let shown = calendar.date(byAdding: .month, value: offset, to: reference) ?? reference
            let month = MoodCalendar.month(containing: shown, entries: entries, calendar: calendar, now: reference)
            next.content = .month(month)
            let selected = picked ?? (offset == 0 ? calendar.startOfDay(for: reference) : nil)
            if let selected {
                next.selectedDay = selected
                next.selectedEntries = entries
                    .filter { calendar.isDate($0.date, inSameDayAs: selected) }
                    .sortedNewestFirst()
            }
        }
        if next != state { state = next }
    }
}
