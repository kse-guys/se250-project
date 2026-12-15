import UIKit

/// One full-width weather page: animated sky, glossy symbol, mood ball, average and entry count.
/// An empty page shows a dimmed symbol and "No <adjective> days logged yet" instead.
final class WeatherPageCell: UICollectionViewCell {
    static let reuseIdentifier = "WeatherPageCell"

    private(set) var sky: WeatherSkyView?
    private var symbolView: GlossySymbolView?
    private var ball: MoodBallView?
    private var condition: WeatherSnapshot.Condition?
    private let stack = UIStackView()
    private let valueLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let emptyLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -24),
        ])

        valueLabel.font = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: .systemFont(ofSize: 56, weight: .bold))
        valueLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.font = .preferredFont(forTextStyle: .headline)
        emptyLabel.font = .preferredFont(forTextStyle: .headline)
        emptyLabel.numberOfLines = 0
        subtitleLabel.numberOfLines = 0
        subtitleLabel.textAlignment = .center
        emptyLabel.textAlignment = .center
        for label in [valueLabel, subtitleLabel, emptyLabel] { label.adjustsFontForContentSizeCategory = true }
        isAccessibilityElement = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    func configure(_ summary: WeatherSummary) {
        if condition != summary.condition { rebuild(for: summary.condition) }
        let condition = summary.condition
        let color = WeatherStyle.textColor(condition)
        let title = condition.title

        for label in [valueLabel, subtitleLabel, emptyLabel] { label.textColor = color }
        let hasEntries = summary.count > 0
        symbolView?.alpha = hasEntries ? 1 : 0.4
        ball?.isHidden = !hasEntries
        valueLabel.isHidden = !hasEntries
        subtitleLabel.isHidden = !hasEntries
        emptyLabel.isHidden = hasEntries
        accessibilityIdentifier = "moodWeather.page.\(condition.rawValue)"

        guard hasEntries, let average = summary.averageMood else {
            let text = "No \(MoodWeatherCalculator.adjective(condition)) days logged yet"
            emptyLabel.text = text
            accessibilityLabel = "\(title). \(text)."
            return
        }
        let entries = summary.count == 1 ? "1 entry" : "\(summary.count) entries"
        valueLabel.text = String(format: "%.1f", average)
        subtitleLabel.text = "\(title) · \(entries)"
        if let mood = summary.roundedMood { ball?.mood = mood }
        let moodTitle = summary.roundedMood?.title ?? ""
        accessibilityLabel = "\(title). Average mood \(valueLabel.text ?? ""), \(moodTitle). \(entries)."
    }

    func setAnimating(_ on: Bool, reduceMotion: Bool) {
        sky?.setAnimating(on, reduceMotion: reduceMotion)
    }

    private func rebuild(for condition: WeatherSnapshot.Condition) {
        self.condition = condition
        sky?.removeFromSuperview()
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let sky = WeatherSkyView(condition: condition)
        sky.frame = contentView.bounds
        sky.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.insertSubview(sky, at: 0)
        self.sky = sky

        let symbol = GlossySymbolView(symbolName: WeatherStyle.symbolName(condition), pointSize: 120)
        let ball = MoodBallView(mood: .okay, size: .large)
        symbolView = symbol
        self.ball = ball
        for view in [symbol, ball, valueLabel, subtitleLabel, emptyLabel] { stack.addArrangedSubview(view) }
    }
}

extension WeatherSnapshot.Condition {
    var title: String { rawValue.capitalized }
}
