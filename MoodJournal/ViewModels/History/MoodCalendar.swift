import Foundation

/// One day in the mood calendar (Vika's ADR 003).
struct MoodCalendarDay: Equatable {
    /// Start of the day in the injected calendar.
    let date: Date
    /// Day of the month, 1–31.
    let day: Int
    /// Mean mood of the day's entries, `nil` when nothing was logged.
    let averageMood: Double?
    let entryCount: Int
    let isToday: Bool
    let isFuture: Bool

    /// The face to draw: the average rounded to the nearest mood, as Insights does.
    var mood: MoodLevel? {
        averageMood.flatMap { MoodLevel(rawValue: Int($0.rounded())) }
    }
}

/// One month of the mood calendar, ready to lay out in a seven-column grid.
struct MoodCalendarMonth: Equatable {
    let start: Date
    /// "December 2026", in the calendar's locale.
    let title: String
    /// Short weekday names, starting with the calendar's first weekday.
    let weekdaySymbols: [String]
    /// Empty cells before day 1, so day 1 sits under its weekday.
    let leadingBlankDays: Int
    let days: [MoodCalendarDay]

    var loggedDayCount: Int { days.filter { $0.entryCount > 0 }.count }

    /// Mean of the daily averages, so every logged day weighs the same (as Insights, ADR 001 of Lena).
    var averageMood: Double? {
        let averages = days.compactMap(\.averageMood)
        guard !averages.isEmpty else { return nil }
        return averages.reduce(0, +) / Double(averages.count)
    }
}

/// Builds calendar months from journal entries. Pure Foundation, so it is unit tested with fixed dates.
enum MoodCalendar {
    static func month(
        containing date: Date,
        entries: [MoodEntry],
        calendar: Calendar,
        now: Date
    ) -> MoodCalendarMonth {
        let interval = calendar.dateInterval(of: .month, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 86_400)
        let start = interval.start
        let today = calendar.startOfDay(for: now)

        var moodsByDay: [Date: [MoodLevel]] = [:]
        for entry in entries where interval.contains(entry.date) {
            moodsByDay[calendar.startOfDay(for: entry.date), default: []].append(entry.mood)
        }

        let dayCount = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        let days: [MoodCalendarDay] = (0..<dayCount).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let moods = moodsByDay[day] ?? []
            let average = moods.isEmpty ? nil : Double(moods.map(\.rawValue).reduce(0, +)) / Double(moods.count)
            return MoodCalendarDay(
                date: day,
                day: offset + 1,
                averageMood: average,
                entryCount: moods.count,
                isToday: day == today,
                isFuture: day > today
            )
        }

        let firstWeekday = calendar.firstWeekday
        let leading = (calendar.component(.weekday, from: start) - firstWeekday + 7) % 7
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let ordered = Array(symbols[(firstWeekday - 1)...] + symbols[..<(firstWeekday - 1)])

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale ?? .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("yMMMM")

        return MoodCalendarMonth(
            start: start,
            title: formatter.string(from: start),
            weekdaySymbols: ordered,
            leadingBlankDays: leading,
            days: days
        )
    }
}
