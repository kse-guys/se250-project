import UIKit

/// The month grid of History's calendar mode: a header with month navigation, the month's summary,
/// weekday names and one cell per day showing the day's mood ball (ADR 003).
final class MoodCalendarView: UIView {
    var onPreviousMonth: (() -> Void)?
    var onNextMonth: (() -> Void)?
    var onSelectDay: ((Date) -> Void)?

    private let previousButton = UIButton(type: .system)
    private let nextButton = UIButton(type: .system)
    private let titleLabel = UILabel()
    private let summaryLabel = UILabel()
    private let weekdayRow = UIStackView()
    private let grid = UIStackView()
    private let accessibilityDate: Date.FormatStyle

    init(calendar: Calendar = .autoupdatingCurrent) {
        accessibilityDate = Date.FormatStyle(date: .complete, time: .omitted,
                                             locale: calendar.locale ?? .autoupdatingCurrent,
                                             calendar: calendar, timeZone: calendar.timeZone)
        super.init(frame: .zero)
        build()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Rendering

    func render(_ month: MoodCalendarMonth, selectedDay: Date?, canShowNextMonth: Bool) {
        titleLabel.text = month.title
        nextButton.isEnabled = canShowNextMonth
        summaryLabel.text = Self.summary(month)

        weekdayRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for symbol in month.weekdaySymbols {
            let label = UILabel()
            label.text = symbol
            label.font = .preferredFont(forTextStyle: .caption1)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = Theme.secondaryText
            label.textAlignment = .center
            // Wraps instead of truncating, so large text never clips the column names.
            label.numberOfLines = 0
            weekdayRow.addArrangedSubview(label)
        }

        grid.arrangedSubviews.forEach { $0.removeFromSuperview() }
        var cells: [UIView] = (0..<month.leadingBlankDays).map { _ in UIView() }
        for day in month.days {
            let cell = MoodCalendarDayView(day: day, isSelected: day.date == selectedDay,
                                           accessibilityDate: day.date.formatted(accessibilityDate))
            cell.addAction(UIAction { [weak self] _ in self?.onSelectDay?(day.date) }, for: .touchUpInside)
            cells.append(cell)
        }
        while cells.count % 7 != 0 { cells.append(UIView()) }
        for start in stride(from: 0, to: cells.count, by: 7) {
            let row = UIStackView(arrangedSubviews: Array(cells[start..<start + 7]))
            row.distribution = .fillEqually
            row.spacing = 4
            grid.addArrangedSubview(row)
        }
    }

    /// "12 days logged · average Good", or a hint when the month is empty.
    static func summary(_ month: MoodCalendarMonth) -> String {
        guard let average = month.averageMood, let mood = MoodLevel(rawValue: Int(average.rounded())) else {
            return "No moods logged this month."
        }
        let days = month.loggedDayCount == 1 ? "1 day logged" : "\(month.loggedDayCount) days logged"
        return "\(days) · average \(mood.title)"
    }

    // MARK: - Building

    private func build() {
        backgroundColor = Theme.card
        layer.cornerRadius = Theme.cornerRadius

        configureArrow(previousButton, symbol: "chevron.left", label: "Previous month", id: "history.calendar.previous")
        configureArrow(nextButton, symbol: "chevron.right", label: "Next month", id: "history.calendar.next")
        previousButton.addAction(UIAction { [weak self] _ in self?.onPreviousMonth?() }, for: .touchUpInside)
        nextButton.addAction(UIAction { [weak self] _ in self?.onNextMonth?() }, for: .touchUpInside)

        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityTraits.insert(.header)
        titleLabel.accessibilityIdentifier = "history.calendar.title"

        summaryLabel.font = .preferredFont(forTextStyle: .footnote)
        summaryLabel.adjustsFontForContentSizeCategory = true
        summaryLabel.textColor = Theme.secondaryText
        summaryLabel.textAlignment = .center
        summaryLabel.numberOfLines = 0
        summaryLabel.accessibilityIdentifier = "history.calendar.summary"

        let header = UIStackView(arrangedSubviews: [previousButton, titleLabel, nextButton])
        header.alignment = .center
        header.spacing = 8

        weekdayRow.distribution = .fillEqually
        weekdayRow.spacing = 4
        // Every day cell reads its full date, so VoiceOver skips the column names.
        weekdayRow.accessibilityElementsHidden = true

        grid.axis = .vertical
        grid.spacing = 4

        let content = UIStackView(arrangedSubviews: [header, summaryLabel, weekdayRow, grid])
        content.axis = .vertical
        content.spacing = 12
        content.setCustomSpacing(4, after: header)
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16)
        ])
    }

    private func configureArrow(_ button: UIButton, symbol: String, label: String, id: String) {
        button.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(textStyle: .headline)),
                        for: .normal)
        button.accessibilityLabel = label
        button.accessibilityIdentifier = id
        button.setContentHuggingPriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }
}

/// One day of the calendar: the day number above the day's mood ball, or a small dot without entries.
final class MoodCalendarDayView: UIControl {
    init(day: MoodCalendarDay, isSelected selected: Bool, accessibilityDate: String) {
        super.init(frame: .zero)
        isSelected = selected
        isEnabled = !day.isFuture

        let number = UILabel()
        number.text = "\(day.day)"
        number.font = .preferredFont(forTextStyle: day.isToday ? .headline : .footnote)
        number.adjustsFontForContentSizeCategory = true
        number.textAlignment = .center
        number.textColor = day.isToday ? tintColor : (day.isFuture ? .tertiaryLabel : .label)

        let marker: UIView
        if let mood = day.mood {
            let ball = MoodBallView(mood: mood, size: .small)
            ball.isAccessibilityElement = false
            marker = ball
        } else {
            let dot = UIView()
            dot.backgroundColor = .tertiarySystemFill
            dot.layer.cornerRadius = 4
            marker = UIView()
            dot.translatesAutoresizingMaskIntoConstraints = false
            marker.addSubview(dot)
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 8),
                dot.heightAnchor.constraint(equalToConstant: 8),
                dot.centerXAnchor.constraint(equalTo: marker.centerXAnchor),
                dot.centerYAnchor.constraint(equalTo: marker.centerYAnchor)
            ])
        }
        let diameter = MoodBallView.Size.small.diameter
        marker.translatesAutoresizingMaskIntoConstraints = false
        marker.isUserInteractionEnabled = false

        let stack = UIStackView(arrangedSubviews: [number, marker])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 2
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            marker.widthAnchor.constraint(equalToConstant: diameter),
            marker.heightAnchor.constraint(equalToConstant: diameter),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])

        layer.cornerRadius = 10
        if selected {
            backgroundColor = tintColor.withAlphaComponent(0.15)
            layer.borderWidth = 1.5
            layer.borderColor = tintColor.cgColor
        }

        isAccessibilityElement = true
        accessibilityLabel = (day.isToday ? "Today, " : "") + accessibilityDate
        accessibilityValue = Self.accessibilityValue(for: day)
        accessibilityTraits = selected ? [.button, .selected] : .button
        if day.isFuture { accessibilityTraits.insert(.notEnabled) }
        accessibilityIdentifier = "history.calendar.day.\(day.day)"

        // The border is a CGColor, so resolve it again when the appearance changes.
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in
            if self.isSelected { self.layer.borderColor = self.tintColor.cgColor }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    static func accessibilityValue(for day: MoodCalendarDay) -> String {
        guard let mood = day.mood else { return "No entries" }
        let entries = day.entryCount == 1 ? "1 entry" : "\(day.entryCount) entries"
        return "\(mood.title), \(entries)"
    }
}
