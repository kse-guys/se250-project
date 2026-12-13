import UIKit

/// Insights tab stand-in: "Coming soon" plus the entry card to Mood & Weather (ADR 014).
final class InsightsPlaceholderViewController: UIViewController {
    private let makeMoodWeather: MoodWeatherFactory

    init(makeMoodWeather: @escaping MoodWeatherFactory) {
        self.makeMoodWeather = makeMoodWeather
        super.init(nibName: nil, bundle: nil)
        title = "Insights"
    }

    deinit { Lifecycle.logDeinit(self) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background

        let soon = UILabel()
        soon.text = "Coming soon"
        soon.font = .preferredFont(forTextStyle: .body)
        soon.adjustsFontForContentSizeCategory = true
        soon.textColor = Theme.secondaryText
        soon.textAlignment = .center

        let card = makeCard()
        let stack = UIStackView(arrangedSubviews: [soon, card])
        stack.axis = .vertical
        stack.spacing = Theme.spacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: Theme.spacing),
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: Theme.spacing),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -Theme.spacing)
        ])
    }

    private func makeCard() -> UIButton {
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
        card.accessibilityTraits = .button
        return card
    }
}
