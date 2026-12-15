import UIKit

final class MoodTagRankingView: UIStackView {
    private let caption = UILabel()
    private let summary = UILabel()
    private let podium = UIStackView()
    private lazy var lowestIcon = symbol("arrow.down", tint: .secondaryLabel)
    private let lowestText = UILabel()
    private let lowest = UIStackView()
    private var ranking: [RankedMoodTag] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 12

        style(caption, as: .subheadline, color: Theme.secondaryText)
        caption.text = "Average mood over the last 30 days"
        style(summary, as: .body)
        summary.accessibilityIdentifier = "insights.tags"
        podium.spacing = 6

        lowest.addArrangedSubview(lowestIcon)
        lowest.addArrangedSubview(lowestText)
        lowest.alignment = .center
        lowest.spacing = 8
        lowest.layer.cornerRadius = Theme.spacing
        lowest.isLayoutMarginsRelativeArrangement = true
        lowest.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12)
        style(lowestText, as: .subheadline)
        lowestText.accessibilityIdentifier = "insights.tags.lowest"

        [caption, summary, podium, lowest].forEach(addArrangedSubview)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
            self.render(self.ranking)
        }
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func render(_ ranking: [RankedMoodTag]) {
        self.ranking = ranking
        for view in podium.arrangedSubviews { view.removeFromSuperview() }
        podium.accessibilityElements = nil
        caption.isHidden = ranking.isEmpty
        podium.isHidden = true
        lowest.isHidden = true
        summary.isHidden = false

        guard let first = ranking.first, let last = ranking.last else {
            summary.text = "No tagged entries in the last 30 days."
            return
        }

        if ranking.count > 1, first.place == last.place {
            let names = ranking.map(\.tag.title).formatted(.list(type: .and))
            summary.text = "\(names) tied at \(score(first.averageMood))."
            return
        }

        summary.isHidden = true
        podium.isHidden = false
        let podiumTags = ranking.prefix { $0.place <= 3 }
        // Include everyone tied at a podium rank. Rows give extra qualifiers enough room.
        let usesRows = podiumTags.count > 3 || traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        podium.axis = usesRows ? .vertical : .horizontal
        podium.alignment = usesRows ? .fill : .bottom
        podium.distribution = usesRows ? .fill : .fillEqually
        let places = podiumTags.enumerated().map { index, result in
            makePlace(for: result, position: index + 1, usesRows: usesRows, showsRank: ranking.count > 1)
        }
        let visualOrder = !usesRows && places.count == 3 ? [places[1], places[0], places[2]] : places
        visualOrder.forEach(podium.addArrangedSubview)
        podium.accessibilityElements = places

        if last.place > 3 {
            let names = ranking.filter { $0.place == last.place }.map(\.tag.title).formatted(.list(type: .and))
            lowestText.text = "Lowest average: \(names) · \(score(last.averageMood))"
            let tint = moodColor(for: last.averageMood)
            lowestIcon.tintColor = tint
            lowest.backgroundColor = tint.withAlphaComponent(0.12)
            lowest.isHidden = false
        }
    }

    private func makePlace(for result: RankedMoodTag, position: Int, usesRows: Bool, showsRank: Bool) -> UIStackView {
        let tint = moodColor(for: result.averageMood)

        let name = UILabel()
        style(name, as: .headline)
        name.text = result.tag.title
        let average = UILabel()
        style(average, as: .title3)
        average.text = score(result.averageMood)
        let text = UIStackView(arrangedSubviews: [name, average])
        text.axis = .vertical
        text.alignment = usesRows ? .leading : .center
        text.spacing = 2

        let tile = UIStackView(arrangedSubviews: [symbol(result.tag.symbolName, tint: tint), text])
        tile.axis = usesRows ? .horizontal : .vertical
        tile.alignment = .center
        tile.spacing = 6
        tile.backgroundColor = tint.withAlphaComponent(0.14)
        tile.layer.cornerRadius = Theme.spacing
        let lift = usesRows ? 0 : CGFloat(3 - result.place) * 8
        tile.isLayoutMarginsRelativeArrangement = true
        tile.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 10 + lift, leading: 8, bottom: 10 + lift, trailing: 8
        )

        let item = UIStackView()
        item.axis = usesRows ? .horizontal : .vertical
        item.alignment = usesRows ? .center : .fill
        item.spacing = 6
        if showsRank {
            let badgeName = result.place == 1 ? "crown.fill" : "\(result.place).circle.fill"
            let badge = symbol(badgeName, tint: result.place == 1 ? .systemYellow : tint)
            item.addArrangedSubview(badge)
        }
        item.addArrangedSubview(tile)
        item.isAccessibilityElement = true
        item.accessibilityIdentifier = "insights.tags.position.\(position)"
        item.accessibilityLabel = showsRank ? "Place \(result.place), \(result.tag.title)" : result.tag.title
        item.accessibilityValue = "\(score(result.averageMood)) out of 5"
        return item
    }

    private func style(_ label: UILabel, as textStyle: UIFont.TextStyle, color: UIColor = .label) {
        label.font = .preferredFont(forTextStyle: textStyle)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.numberOfLines = 0
    }

    private func symbol(_ name: String, tint: UIColor) -> UIImageView {
        let image = UIImageView(image: UIImage(systemName: name))
        image.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .headline)
        image.tintColor = tint
        image.contentMode = .scaleAspectFit
        image.setContentHuggingPriority(.required, for: .horizontal)
        image.setContentCompressionResistancePriority(.required, for: .horizontal)
        image.isAccessibilityElement = false
        return image
    }

    private func score(_ average: Double) -> String {
        average.formatted(.number.precision(.fractionLength(1)))
    }

    private func moodColor(for average: Double) -> UIColor {
        (MoodLevel(rawValue: Int(average.rounded())) ?? .okay).baseColor
    }
}
