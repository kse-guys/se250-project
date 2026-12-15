import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class ComponentViewsTests: XCTestCase {
    private var haptics: SpyHaptics!
    private var motion: FixedMotionPreferences!

    override func setUpWithError() throws {
        haptics = SpyHaptics()
        motion = FixedMotionPreferences(reduceMotion: true)
    }

    override func tearDownWithError() throws {
        haptics = nil
        motion = nil
    }

    private func makePicker() -> MoodPickerView {
        MoodPickerView(idPrefix: "today.mood", haptics: haptics, motion: motion)
    }

    private func button(_ id: String, in view: UIView) throws -> UIButton {
        try XCTUnwrap(allButtons(in: view).first { $0.accessibilityIdentifier == id }, "no button \(id)")
    }

    private func allButtons(in view: UIView) -> [UIButton] {
        var result: [UIButton] = []
        for sub in view.subviews {
            if let button = sub as? UIButton { result.append(button) }
            result += allButtons(in: sub)
        }
        return result
    }

    private func allLabelTexts(in view: UIView) -> [String] {
        var result: [String] = []
        for sub in view.subviews where !sub.isHidden {
            if let label = sub as? UILabel, let text = label.text { result.append(text) }
            result += allLabelTexts(in: sub)
        }
        return result
    }

    // MARK: - Picker

    func testPickerHasFiveButtonsWithIdentifiers() {
        let sut = makePicker()
        let ids = allButtons(in: sut).compactMap(\.accessibilityIdentifier)
        XCTAssertEqual(ids, (1...5).map { "today.mood.\($0)" })
        XCTAssertEqual(allButtons(in: sut).compactMap(\.accessibilityLabel), MoodLevel.allCases.map(\.title))
    }

    func testPickerTapCallsOnSelectAndPlaysHaptic() throws {
        let sut = makePicker()
        var received: [MoodLevel] = []
        sut.onSelect = { received.append($0) }

        try button("today.mood.4", in: sut).sendActions(for: .touchUpInside)

        XCTAssertEqual(received, [.good])
        XCTAssertEqual(haptics.events, [.lightImpact])
    }

    func testDisabledPickerDoesNotSelect() throws {
        let sut = makePicker()
        var called = false
        sut.onSelect = { _ in called = true }
        sut.isEnabled = false

        let tapped = try button("today.mood.2", in: sut)
        tapped.sendActions(for: .touchUpInside)

        XCTAssertFalse(called)
        XCTAssertTrue(haptics.events.isEmpty)
        XCTAssertTrue(allButtons(in: sut).allSatisfy { !$0.isEnabled })
    }

    func testDisablingPickerDimsButtonsAtOnceAndMarksThemNotEnabled() {
        let sut = makePicker()

        sut.isEnabled = false

        let buttons = allButtons(in: sut)
        XCTAssertTrue(buttons.allSatisfy { $0.alpha == 0.5 }, "dimmed without waiting for a layout pass")
        XCTAssertTrue(buttons.allSatisfy { $0.accessibilityTraits.contains(.notEnabled) })

        sut.isEnabled = true

        XCTAssertTrue(buttons.allSatisfy { $0.alpha == 1 })
        XCTAssertTrue(buttons.allSatisfy { !$0.accessibilityTraits.contains(.notEnabled) })
    }

    func testSelectedPickerButtonHasSelectedTrait() throws {
        let sut = makePicker()
        sut.selected = .great

        XCTAssertTrue(try button("today.mood.5", in: sut).accessibilityTraits.contains(.selected))
        XCTAssertFalse(try button("today.mood.1", in: sut).accessibilityTraits.contains(.selected))
    }

    func testPickerWrapsToTwoRowsAtAccessibilitySize() {
        let sut = makePicker()
        let host = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
        host.traitOverrides.preferredContentSizeCategory = .accessibilityExtraLarge
        host.isHidden = false
        host.addSubview(sut)
        sut.frame = CGRect(x: 0, y: 0, width: 390, height: 200)
        sut.layoutIfNeeded()

        let ys = Set(allButtons(in: sut).map { $0.convert($0.bounds, to: sut).minY })
        XCTAssertEqual(ys.count, 2)
    }

    // MARK: - Tag chips

    func testChipsToggleAndSelectedTrait() throws {
        let sut = TagChipsView(haptics: haptics, motion: motion)
        var toggled: [MoodTag] = []
        sut.onToggle = { toggled.append($0) }
        sut.frame = CGRect(x: 0, y: 0, width: 320, height: 10)
        sut.layoutIfNeeded()

        try button("form.tag.sport", in: sut).sendActions(for: .touchUpInside)
        sut.render(selected: [.sport], tint: .systemGreen)

        XCTAssertEqual(toggled, [.sport])
        XCTAssertEqual(haptics.events, [.selection])
        XCTAssertTrue(try button("form.tag.sport", in: sut).accessibilityTraits.contains(.selected))
        XCTAssertFalse(try button("form.tag.work", in: sut).accessibilityTraits.contains(.selected))
        XCTAssertEqual(allButtons(in: sut).count, MoodTag.allCases.count)
    }

    func testChipsWrapOntoSeveralLinesWhenNarrow() {
        let sut = TagChipsView(haptics: haptics, motion: motion)
        sut.frame = CGRect(x: 0, y: 0, width: 160, height: 10)
        sut.layoutIfNeeded()

        let ys = Set(allButtons(in: sut).map(\.frame.minY))
        XCTAssertGreaterThan(ys.count, 1)
    }

    // MARK: - Latest card

    private func entry(tags: Set<MoodTag> = [.work, .sport], weather: WeatherSnapshot? = nil) -> MoodEntry {
        MoodEntry(date: Fixtures.referenceDate, mood: .good, tags: tags, weather: weather)
    }

    func testLatestCardEmptyText() {
        let sut = LatestEntryCardView()
        sut.render(nil, phase: .ready)

        XCTAssertEqual(sut.accessibilityLabel, "Tap a mood above to log how you feel.")
        XCTAssertTrue(allLabelTexts(in: sut).contains("Tap a mood above to log how you feel."))
        XCTAssertFalse(sut.isEnabled)
    }

    func testDisabledLatestCardTellsAccessibilityItIsNotEnabled() {
        let sut = LatestEntryCardView()

        sut.render(nil, phase: .ready)
        XCTAssertTrue(sut.accessibilityTraits.contains(.notEnabled), "a disabled control must say so (accessibility audit)")

        sut.render(entry(), phase: .ready)
        XCTAssertFalse(sut.accessibilityTraits.contains(.notEnabled))
    }

    func testLatestCardBallStaysRoundOnAWideCard() throws {
        let sut = LatestEntryCardView(frame: CGRect(x: 0, y: 0, width: 370, height: 100))
        sut.render(entry(tags: [.sport]), phase: .ready)

        sut.layoutIfNeeded()

        let ball = try XCTUnwrap(allSubviews(of: sut).compactMap { $0 as? MoodBallView }.first)
        XCTAssertEqual(ball.bounds.size, CGSize(width: 44, height: 44), "the stack must not stretch the ball")
    }

    private func allSubviews(of view: UIView) -> [UIView] {
        view.subviews + view.subviews.flatMap(allSubviews)
    }

    func testLatestCardReadFailedText() {
        let sut = LatestEntryCardView()
        sut.render(nil, phase: .readFailed(message: "Could not read"))

        XCTAssertTrue(allLabelTexts(in: sut).contains("Could not read"))
        XCTAssertFalse(sut.isEnabled)
    }

    func testLatestCardLoadingShowsNothing() {
        let sut = LatestEntryCardView()
        sut.render(nil, phase: .loading)

        XCTAssertTrue(allLabelTexts(in: sut).isEmpty)
        XCTAssertFalse(sut.isEnabled)
        XCTAssertFalse(sut.isAccessibilityElement)
    }

    func testLatestCardAccessibilityLabel() {
        let sut = LatestEntryCardView()
        sut.render(entry(), phase: .ready)
        let time = Fixtures.referenceDate.formatted(.dateTime.hour().minute())

        XCTAssertEqual(sut.accessibilityLabel, "Latest: Good, Work and Sport, \(time). Edit")
        XCTAssertEqual(sut.accessibilityIdentifier, "today.latest")
        XCTAssertTrue(allLabelTexts(in: sut).contains("Work, Sport · \(time)"))
    }

    func testLatestCardWithoutTagsSaysNoTags() {
        let sut = LatestEntryCardView()
        sut.render(entry(tags: []), phase: .ready)
        let time = Fixtures.referenceDate.formatted(.dateTime.hour().minute())

        XCTAssertEqual(sut.accessibilityLabel, "Latest: Good, no tags, \(time). Edit")
    }

    func testLatestCardTapCallsOnTapOnlyWhenEntryShown() {
        let sut = LatestEntryCardView()
        var taps = 0
        sut.onTap = { taps += 1 }

        sut.render(nil, phase: .ready)
        sut.sendActions(for: .touchUpInside)
        sut.render(entry(), phase: .ready)
        sut.sendActions(for: .touchUpInside)

        XCTAssertEqual(taps, 1)
    }

    // MARK: - Memory

    func testPickerIsDeallocated() {
        assertDeallocated({ self.makePicker() }) { picker in
            picker.selected = .good
            picker.onSelect = { _ in }
        }
    }

    func testChipsAreDeallocated() {
        assertDeallocated({ TagChipsView(haptics: self.haptics, motion: self.motion) }) { chips in
            chips.onToggle = { _ in }
            chips.render(selected: [.work], tint: .red)
        }
    }

    func testLatestCardIsDeallocated() {
        assertDeallocated({ LatestEntryCardView() }) { card in
            card.onTap = {}
            card.render(self.entry(), phase: .ready)
        }
    }
}
