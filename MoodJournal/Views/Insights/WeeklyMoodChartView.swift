import UIKit

final class WeeklyMoodChartView: UIView {
    private let columns = UIStackView()
    private let plot = UILayoutGuide()
    private let tickSize = MoodBallView.Size.small
    private let maximumMood = CGFloat(MoodLevel.great.rawValue)

    override init(frame: CGRect) {
        super.init(frame: frame)
        columns.distribution = .fillEqually
        columns.spacing = 4
        columns.translatesAutoresizingMaskIntoConstraints = false
        addSubview(columns)
        addLayoutGuide(plot)

        let plotHeight = (tickSize.diameter + 5) * maximumMood
        NSLayoutConstraint.activate([
            columns.topAnchor.constraint(equalTo: topAnchor, constant: tickSize.diameter / 2),
            columns.trailingAnchor.constraint(equalTo: trailingAnchor),
            columns.bottomAnchor.constraint(equalTo: bottomAnchor),
            plot.topAnchor.constraint(equalTo: columns.topAnchor),
            plot.leadingAnchor.constraint(equalTo: columns.leadingAnchor),
            plot.trailingAnchor.constraint(equalTo: columns.trailingAnchor),
            plot.heightAnchor.constraint(equalToConstant: plotHeight)
        ])
        buildScale(plotHeight: plotHeight)
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func buildScale(plotHeight: CGFloat) {
        for mood in MoodLevel.allCases.reversed() {
            let tick = MoodBallView(mood: mood, size: tickSize)
            tick.isAccessibilityElement = false
            tick.translatesAutoresizingMaskIntoConstraints = false
            addSubview(tick)

            let offset = plotHeight * (1 - CGFloat(mood.rawValue) / maximumMood)
            let line = UIView()
            line.backgroundColor = .separator
            line.translatesAutoresizingMaskIntoConstraints = false
            insertSubview(line, belowSubview: columns)
            NSLayoutConstraint.activate([
                tick.leadingAnchor.constraint(equalTo: leadingAnchor),
                tick.widthAnchor.constraint(equalToConstant: tickSize.diameter),
                tick.heightAnchor.constraint(equalTo: tick.widthAnchor),
                columns.leadingAnchor.constraint(equalTo: tick.trailingAnchor, constant: 8),
                tick.centerYAnchor.constraint(equalTo: plot.topAnchor, constant: offset),
                line.leadingAnchor.constraint(equalTo: plot.leadingAnchor),
                line.trailingAnchor.constraint(equalTo: plot.trailingAnchor),
                line.centerYAnchor.constraint(equalTo: tick.centerYAnchor),
                line.heightAnchor.constraint(equalToConstant: 0.5)
            ])
        }
    }

    func render(_ points: [DailyMoodPoint]) {
        for column in columns.arrangedSubviews { column.removeFromSuperview() }
        for (index, point) in points.enumerated() {
            let barArea = UIView()

            if let mood = point.averageMood {
                let bar = UIView()
                let level = MoodLevel(rawValue: Int(mood.rounded())) ?? .okay
                bar.backgroundColor = level.baseColor
                bar.layer.cornerRadius = 5
                bar.translatesAutoresizingMaskIntoConstraints = false
                barArea.addSubview(bar)
                NSLayoutConstraint.activate([
                    bar.centerXAnchor.constraint(equalTo: barArea.centerXAnchor),
                    bar.bottomAnchor.constraint(equalTo: barArea.bottomAnchor),
                    bar.widthAnchor.constraint(equalTo: barArea.widthAnchor, multiplier: 0.56),
                    bar.heightAnchor.constraint(equalTo: barArea.heightAnchor, multiplier: CGFloat(mood) / maximumMood)
                ])
            }

            let day = UILabel()
            day.text = point.day.formatted(.dateTime.weekday(.narrow))
            day.font = .preferredFont(forTextStyle: .caption1)
            day.adjustsFontForContentSizeCategory = true
            day.adjustsFontSizeToFitWidth = true
            day.minimumScaleFactor = 0.75
            day.textColor = Theme.secondaryText
            day.textAlignment = .center

            let column = UIStackView(arrangedSubviews: [barArea, day])
            column.axis = .vertical
            column.spacing = 6
            column.isAccessibilityElement = true
            column.accessibilityIdentifier = "insights.chart.day.\(index)"
            column.accessibilityLabel = point.day.formatted(.dateTime.weekday(.wide).month().day())
            column.accessibilityValue = point.averageMood.map {
                "\($0.formatted(.number.precision(.fractionLength(0...1)))) out of 5"
            } ?? "No entry"
            columns.addArrangedSubview(column)
            barArea.heightAnchor.constraint(equalTo: plot.heightAnchor).isActive = true
        }
    }
}
