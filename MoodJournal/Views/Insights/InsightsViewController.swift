import Combine
import UIKit

final class InsightsViewController: UIViewController {
    private let viewModel: InsightsViewModel
    private let makeMoodWeather: MoodWeatherFactory
    private var subscription: AnyCancellable?

    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    private let statusLabel = UILabel()
    private let dashboard = UIStackView()
    private let averages = UIStackView()
    private let weeklyAverage = AverageMoodView()
    private let monthlyAverage = AverageMoodView()
    private let streak = UILabel()
    private let chart = WeeklyMoodChartView()
    private let tags = MoodTagRankingView()

    init(viewModel: InsightsViewModel, makeMoodWeather: @escaping MoodWeatherFactory) {
        self.viewModel = viewModel
        self.makeMoodWeather = makeMoodWeather
        super.init(nibName: nil, bundle: nil)
        title = "Insights"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit { Lifecycle.logDeinit(self) }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        buildViews()
        updateAverageLayout()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
            self.updateAverageLayout()
        }
        subscription = viewModel.$state.sink { [weak self] state in self?.render(state) }
    }

    private func buildViews() {
        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        configure(statusLabel, style: .body, color: Theme.secondaryText)
        loadingIndicator.hidesWhenStopped = false
        loadingIndicator.accessibilityLabel = "Loading insights"
        loadingIndicator.accessibilityIdentifier = "insights.loading"
        averages.distribution = .fillEqually
        averages.spacing = Theme.spacing
        weeklyAverage.accessibilityIdentifier = "insights.weeklyAverage"
        monthlyAverage.accessibilityIdentifier = "insights.monthlyAverage"
        streak.accessibilityIdentifier = "insights.streak"
        configure(streak, style: .title2)
        averages.addArrangedSubview(metric("Last 7 days", value: weeklyAverage))
        averages.addArrangedSubview(metric("Last 30 days", value: monthlyAverage))
        let summaryCard = card([
            heading("Average mood"),
            averages,
            metric("Current streak", value: streak)
        ])

        let chartCard = card([heading("Daily mood"), chart])

        let tagsCard = card([heading("Mood by tag"), tags])

        dashboard.axis = .vertical
        dashboard.spacing = Theme.spacing
        [summaryCard, chartCard, tagsCard].forEach(dashboard.addArrangedSubview)

        let content = UIStackView(arrangedSubviews: [loadingIndicator, statusLabel, dashboard, makeWeatherCard()])
        content.axis = .vertical
        content.spacing = Theme.spacing
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Theme.spacing),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: Theme.spacing),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -Theme.spacing),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Theme.spacing),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -2 * Theme.spacing)
        ])
    }

    private func updateAverageLayout() {
        averages.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
    }

    private func render(_ state: InsightsState) {
        let isLoading = state == .loading
        if isLoading { loadingIndicator.startAnimating() } else { loadingIndicator.stopAnimating() }
        loadingIndicator.isHidden = !isLoading
        dashboard.isHidden = true
        statusLabel.isHidden = false

        switch state {
        case .loading:
            statusLabel.isHidden = true
        case .empty:
            statusLabel.text = "Log a mood to see your insights here."
            statusLabel.accessibilityIdentifier = "insights.empty"
        case .noRecentEntries:
            statusLabel.text = "No moods logged in the last 30 days."
            statusLabel.accessibilityIdentifier = "insights.noRecentEntries"
        case .readFailed(let message):
            statusLabel.text = message
            statusLabel.accessibilityIdentifier = "insights.error"
        case .populated(let insights):
            statusLabel.isHidden = true
            dashboard.isHidden = false
            weeklyAverage.render(insights.weeklyAverage)
            monthlyAverage.render(insights.monthlyAverage)
            let days = insights.currentStreak
            streak.text = days == 1 ? "1 day" : "\(days) days"
            chart.render(insights.weeklyChart)
            tags.render(insights.rankedTags)
        }
    }

    private func heading(_ title: String) -> UILabel {
        let label = UILabel()
        configure(label, style: .headline)
        label.text = title
        label.accessibilityTraits.insert(.header)
        return label
    }

    private func metric(_ title: String, value: UIView) -> UIStackView {
        let label = UILabel()
        configure(label, style: .subheadline, color: Theme.secondaryText)
        label.text = title
        let stack = UIStackView(arrangedSubviews: [label, value])
        stack.axis = .vertical
        stack.spacing = 4
        return stack
    }

    private func configure(_ label: UILabel, style: UIFont.TextStyle, color: UIColor = .label) {
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.numberOfLines = 0
    }

    private func card(_ views: [UIView]) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 12
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
        stack.backgroundColor = Theme.card
        stack.layer.cornerRadius = Theme.cornerRadius
        return stack
    }

    private func makeWeatherCard() -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.title = "Mood & Weather"
        configuration.image = UIImage(systemName: "chevron.right")
        configuration.imagePlacement = .trailing
        configuration.imagePadding = Theme.spacing
        configuration.baseForegroundColor = .label
        configuration.background.backgroundColor = Theme.card
        configuration.background.cornerRadius = Theme.cornerRadius
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20)
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.preferredFont(forTextStyle: .headline)
            return outgoing
        }
        let card = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in
            guard let self else { return }
            navigationController?.pushViewController(makeMoodWeather(), animated: true)
        })
        card.contentHorizontalAlignment = .fill
        card.accessibilityIdentifier = "insights.moodWeather"
        card.accessibilityLabel = "Mood & Weather"
        card.accessibilityTraits.insert(.button)
        return card
    }
}

private final class AverageMoodView: UIStackView {
    private let ball = MoodBallView(mood: .okay, size: .medium)
    private let placeholder = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        alignment = .center
        isAccessibilityElement = true
        ball.isAccessibilityElement = false
        ball.setContentHuggingPriority(.required, for: .horizontal)
        placeholder.isAccessibilityElement = false
        placeholder.text = "—"
        placeholder.font = .preferredFont(forTextStyle: .title2)
        placeholder.adjustsFontForContentSizeCategory = true
        [ball, placeholder, UIView()].forEach(addArrangedSubview)
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func render(_ average: Double?) {
        let mood = average.flatMap { MoodLevel(rawValue: Int($0.rounded())) }
        ball.isHidden = mood == nil
        placeholder.isHidden = mood != nil
        if let mood { ball.mood = mood }
        accessibilityLabel = mood?.title ?? "No entries"
        accessibilityValue = average.map { "\($0.formatted(.number.precision(.fractionLength(0...1)))) out of 5" }
    }
}
