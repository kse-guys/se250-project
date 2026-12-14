import Combine
import Foundation

/// One section of History: the entries of one calendar week, newest first.
struct HistoryWeek: Equatable {
    /// Start of the week in the injected calendar. Also the section's identity in the table.
    let start: Date
    /// "This week", "Last week" or the date range, for example "Nov 17 – 23".
    let title: String
    let entries: [MoodEntry]
}

/// Everything the History screen renders, in one value (Olesia's ADR 004 pattern).
struct HistoryState: Equatable {
    enum Content: Equatable {
        /// The store has not been read yet.
        case loading
        /// The journal has no entries at all.
        case empty
        /// The journal has entries, but none match the search or the tag filter.
        case noMatches
        /// The store could not be read; the message is the repository's user-facing text.
        case readFailed(String)
        case weeks([HistoryWeek])
    }

    var content: Content = .loading
    /// The search text in effect (after the debounce, trimmed), so `noMatches` can say what to clear.
    var searchQuery = ""
    var selectedTags: Set<MoodTag> = []
    /// Set when a delete fails; cleared with `dismissDeleteError()`.
    var deleteErrorMessage: String?
}

/// State of the History tab (Vika's ADR 001 and 002): the journal grouped by week, filtered by
/// a debounced search and by tags. No UIKit: the controller renders `state` and calls the actions.
final class HistoryViewModel {
    typealias SearchDebounce = (AnyPublisher<String, Never>) -> AnyPublisher<String, Never>

    static let searchDelay: DispatchQueue.SchedulerTimeType.Stride = .milliseconds(300)

    /// The app's debounce: waits until typing pauses, then delivers on the main queue.
    static let debounceOnMain: SearchDebounce = { text in
        text.debounce(for: searchDelay, scheduler: DispatchQueue.main).eraseToAnyPublisher()
    }

    @Published private(set) var state = HistoryState()

    private let repository: MoodRepository
    private let calendar: Calendar
    private let now: () -> Date
    private let rangeFormatter: DateIntervalFormatter
    private let searchText = PassthroughSubject<String, Never>()
    private let selectedTags = CurrentValueSubject<Set<MoodTag>, Never>([])
    private var subscription: AnyCancellable?
    private var deletions: [MoodEntry.ID: AnyCancellable] = [:]

    init(
        repository: MoodRepository,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = Date.init,
        dayChanges: AnyPublisher<Void, Never>,
        searchDebounce: SearchDebounce = HistoryViewModel.debounceOnMain
    ) {
        self.repository = repository
        self.calendar = calendar
        self.now = now
        rangeFormatter = DateIntervalFormatter()
        rangeFormatter.calendar = calendar
        rangeFormatter.timeZone = calendar.timeZone
        rangeFormatter.locale = calendar.locale ?? .autoupdatingCurrent

        // Only typing is debounced: the empty query is there from the start, so the first
        // list is not held back by the delay.
        let query = searchDebounce(
            searchText
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .eraseToAnyPublisher()
        )
        .prepend("")
        .removeDuplicates()

        // The repository and the significant-time-change notifications deliver on main.
        subscription = Publishers.CombineLatest4(
            repository.entriesPublisher,
            repository.loadOutcomePublisher,
            Publishers.CombineLatest(query, selectedTags),
            dayChanges.prepend(())
        )
        .sink { [weak self] entries, outcome, filter, _ in
            self?.apply(entries: entries, outcome: outcome, query: filter.0, tags: filter.1)
        }
    }

    deinit { Lifecycle.logDeinit(self) }

    // MARK: - Actions

    /// Called on every keystroke; the list follows after the debounce.
    func setSearchText(_ text: String) {
        searchText.send(text)
    }

    /// Adds or removes a tag from the filter. An entry must have every selected tag.
    func toggleTag(_ tag: MoodTag) {
        var tags = selectedTags.value
        if tags.contains(tag) { tags.remove(tag) } else { tags.insert(tag) }
        setTags(tags)
    }

    func clearTags() {
        setTags([])
    }

    /// Clears the search and the tag filter, for the "no matching entries" state.
    func clearFilters() {
        searchText.send("")
        setTags([])
    }

    /// Deletes an entry. The list updates through `entriesPublisher` (before the repository
    /// reports success, ADR 004); a failure sets `deleteErrorMessage`. `notFound` means the entry is
    /// already gone (deleted elsewhere), so it counts as done. `completion` gets `true` once the
    /// entry is gone and `false` if it is still there, so the swipe action can report the real result.
    func delete(_ id: MoodEntry.ID, completion: @escaping (Bool) -> Void = { _ in }) {
        guard deletions[id] == nil else { return completion(false) }
        var finished = false
        let cancellable = repository.delete(id: id).sink(receiveCompletion: { [weak self] result in
            finished = true
            self?.deletions[id] = nil
            switch result {
            case .finished:
                completion(true)
            case .failure(.notFound):
                completion(true)
            case .failure(let error):
                self?.state.deleteErrorMessage = error.localizedDescription
                completion(false)
            }
        }, receiveValue: { _ in })
        // A repository may finish synchronously (the mock does); keep only work still in flight.
        if !finished { deletions[id] = cancellable }
    }

    func dismissDeleteError() {
        state.deleteErrorMessage = nil
    }

    // MARK: - Rules

    /// Search rule (ADR 002): every word of the query must appear in the note, the mood name or a
    /// tag name, ignoring case and diacritics. Tag rule: the entry has every selected tag.
    static func matches(_ entry: MoodEntry, query: String, tags: Set<MoodTag>) -> Bool {
        guard tags.isSubset(of: entry.tags) else { return false }
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }
        let fields = [entry.note, entry.mood.title] + entry.tags.map(\.title)
        return words.allSatisfy { word in
            fields.contains { $0.localizedStandardContains(word) }
        }
    }

    // MARK: - Private

    private func setTags(_ tags: Set<MoodTag>) {
        selectedTags.send(tags)
        // While the store is still loading the pipeline has not run, so keep the menu in step here.
        if state.selectedTags != tags { state.selectedTags = tags }
    }

    private func apply(entries: [MoodEntry], outcome: LoadOutcome, query: String, tags: Set<MoodTag>) {
        var next = state
        next.searchQuery = query
        next.selectedTags = tags
        if case .readFailed(let message) = outcome {
            next.content = .readFailed(RepositoryError.readFailed(message).localizedDescription)
        } else if entries.isEmpty {
            next.content = .empty
        } else {
            let matching = entries.sortedNewestFirst().filter { Self.matches($0, query: query, tags: tags) }
            next.content = matching.isEmpty ? .noMatches : .weeks(group(matching))
        }
        if next != state { state = next }
    }

    /// Groups entries that are already newest first; the weeks come out newest first too.
    private func group(_ entries: [MoodEntry]) -> [HistoryWeek] {
        let reference = now()
        var order: [Date] = []
        var byWeek: [Date: [MoodEntry]] = [:]
        for entry in entries {
            let start = weekStart(of: entry.date)
            if byWeek[start] == nil { order.append(start) }
            byWeek[start, default: []].append(entry)
        }
        return order.map { start in
            HistoryWeek(start: start, title: title(forWeekStarting: start, now: reference), entries: byWeek[start] ?? [])
        }
    }

    private func weekStart(of date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    private func title(forWeekStarting start: Date, now: Date) -> String {
        let thisWeek = weekStart(of: now)
        if start == thisWeek { return "This week" }
        if let dayBefore = calendar.date(byAdding: .day, value: -1, to: thisWeek), start == weekStart(of: dayBefore) {
            return "Last week"
        }
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
        let sameYear = calendar.isDate(end, equalTo: now, toGranularity: .year)
            && calendar.isDate(start, equalTo: now, toGranularity: .year)
        rangeFormatter.dateTemplate = sameYear ? "MMMd" : "yMMMd"
        return rangeFormatter.string(from: start, to: end)
    }
}
