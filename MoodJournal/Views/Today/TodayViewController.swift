import Combine
import UIKit

/// The Log tab's Today screen: the jar of today's moods, the mood picker and the latest entry card
/// (design 5.1). Opens the entry form through `makeEntryForm` and keeps the jar's animations
/// waiting while the form or another tab covers it (ADR 005).
final class TodayViewController: UIViewController {
    private let viewModel: TodayViewModel
    private let container: MoodContainerView
    private let makeEntryForm: EntryFormFactory
    private let motion: MotionPreferences
    private let tilt: TiltProviding
    private let appearanceStore: AppearanceStore
    private let appearanceItem = UIBarButtonItem(image: UIImage(systemName: "circle.lefthalf.filled"), style: .plain, target: nil, action: nil)

    private let scrollView = UIScrollView()
    private let picker: MoodPickerView
    private let latestCard = LatestEntryCardView()
    private let moreBadge = UILabel()
    private var isOnScreen = false
    private var isShowingNotice = false
    private var cancellables = Set<AnyCancellable>()

    init(
        viewModel: TodayViewModel,
        container: MoodContainerView,
        makeEntryForm: @escaping EntryFormFactory,
        haptics: HapticsPlaying,
        motion: MotionPreferences,
        tilt: TiltProviding,
        appearanceStore: AppearanceStore
    ) {
        self.viewModel = viewModel
        self.container = container
        self.makeEntryForm = makeEntryForm
        self.motion = motion
        self.tilt = tilt
        self.appearanceStore = appearanceStore
        picker = MoodPickerView(idPrefix: "today.mood", haptics: haptics, motion: motion)
        super.init(nibName: nil, bundle: nil)
        // The jar knows only the balls it shows; this screen also knows the hidden "+N", so it is
        // the only writer of the jar's VoiceOver label (see `render`).
        (container as? JarView)?.ownsAccessibilityLabel = false
        title = "Today"
        navigationItem.largeTitleDisplayMode = .always
        appearanceItem.accessibilityLabel = "Appearance"
        appearanceItem.accessibilityIdentifier = "today.appearance"
        appearanceItem.menu = makeAppearanceMenu()
        navigationItem.rightBarButtonItem = appearanceItem
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        buildLayout()

        picker.onSelect = { [weak self] mood in self?.presentForm(.new(mood)) }
        latestCard.onTap = { [weak self] in
            guard let self, let latest = viewModel.state.latest, viewModel.state.canLog else { return }
            presentForm(.edit(latest))
        }
        bind()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isOnScreen = true
        viewModel.setJarVisible(true)
        startTiltIfVisible()
        presentNoticeIfNeeded()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isOnScreen = false
        viewModel.setJarVisible(false)
        tilt.stop()
    }

    // MARK: - Appearance

    private func makeAppearanceMenu() -> UIMenu {
        let current = appearanceStore.mode
        let actions = AppearanceMode.allCases.map { mode in
            UIAction(title: mode.title, state: mode == current ? .on : .off) { [weak self] _ in
                self?.appearanceStore.mode = mode
            }
        }
        return UIMenu(children: actions)
    }

    // MARK: - Bindings

    private func bind() {
        appearanceStore.changes
            .sink { [weak self] _ in
                guard let self else { return }
                appearanceItem.menu = makeAppearanceMenu()
            }
            .store(in: &cancellables)

        viewModel.$state
            .sink { [weak self] state in self?.render(state) }
            .store(in: &cancellables)

        viewModel.jarUpdates
            .sink { [weak self] update in
                guard let self else { return }
                container.apply(update, reduceMotion: motion.isReduceMotionEnabled)
                if update.isInitial { container.setBalls(viewModel.state.balls) }
            }
            .store(in: &cancellables)

        tilt.gravity
            .sink { [weak self] gravity in
                guard let self, !motion.isReduceMotionEnabled else { return }
                container.setTilt(gravity)
            }
            .store(in: &cancellables)

        motion.changes
            .sink { [weak self] reduceMotion in
                guard let self else { return }
                // An empty update carries the new flag, so the jar stops or restarts its shimmer now.
                container.apply(.none, reduceMotion: reduceMotion)
                if reduceMotion {
                    tilt.stop()
                } else {
                    startTiltIfVisible()
                }
            }
            .store(in: &cancellables)
    }

    private func render(_ state: TodayState) {
        picker.isEnabled = state.canLog
        latestCard.render(state.latest, phase: state.phase)
        moreBadge.text = "+\(state.hiddenCount)"
        moreBadge.isHidden = state.hiddenCount == 0
        container.accessibilityLabel = Self.jarLabel(for: state)
        presentNoticeIfNeeded()
    }

    // MARK: - Recovery notice

    /// Shows the recovery notice once, when Today is on screen and nothing else is presented.
    private func presentNoticeIfNeeded() {
        guard let notice = viewModel.state.notice, !isShowingNotice,
              viewIfLoaded?.window != nil, presentedViewController == nil else { return }
        isShowingNotice = true
        let alert = UIAlertController(title: "Journal Restored", message: notice, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.acknowledgeNotice()
        })
        present(alert, animated: true)
    }

    /// The OK button of the recovery notice.
    func acknowledgeNotice() {
        isShowingNotice = false
        viewModel.dismissNotice()
    }

    /// "Today, 3 entries: Good, Bad, Great" (design 8), from the state so VoiceOver is never stale.
    private static func jarLabel(for state: TodayState) -> String {
        let moods = state.balls.map(\.mood.title)
        let more = state.hiddenCount > 0 ? ", and \(state.hiddenCount) more" : ""
        switch moods.count {
        case 0: return "Today, no entries yet"
        case 1: return "Today, 1 entry: \(moods[0])\(more)"
        default: return "Today, \(moods.count + state.hiddenCount) entries: \(moods.joined(separator: ", "))\(more)"
        }
    }

    // MARK: - Entry form

    private func presentForm(_ mode: EntryFormMode) {
        guard presentedViewController == nil else { return }
        // Before presenting: the repository publishes the new entry while the sheet still covers the jar.
        viewModel.setJarVisible(false)
        let presented = makeEntryForm(mode) { [weak self] in self?.formDidDismiss() }
        // The sheet covers the jar, so tilt pauses until Today shows again (design 6, row 6).
        tilt.stop()
        present(presented, animated: true)
    }

    private func formDidDismiss() {
        viewModel.setJarVisible(true)
        startTiltIfVisible()
        presentNoticeIfNeeded()
    }

    /// Tilt runs only while the jar is really on screen: Today visible, no sheet, no Reduce Motion.
    private func startTiltIfVisible() {
        guard isOnScreen, presentedViewController == nil, !motion.isReduceMotionEnabled else { return }
        tilt.start()
    }

    // MARK: - Layout

    private func buildLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let jarHolder = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        jarHolder.addSubview(container)

        moreBadge.accessibilityIdentifier = "today.jar.more"
        moreBadge.isAccessibilityElement = false   // the jar's label says "and N more"
        moreBadge.font = .preferredFont(forTextStyle: .footnote)
        moreBadge.adjustsFontForContentSizeCategory = true
        moreBadge.textColor = Theme.secondaryText
        moreBadge.isHidden = true
        moreBadge.translatesAutoresizingMaskIntoConstraints = false
        jarHolder.addSubview(moreBadge)

        let pickerCard = UIView()
        pickerCard.backgroundColor = Theme.card
        pickerCard.layer.cornerRadius = Theme.cornerRadius
        picker.translatesAutoresizingMaskIntoConstraints = false
        pickerCard.addSubview(picker)

        let stack = UIStackView(arrangedSubviews: [jarHolder, pickerCard, latestCard])
        stack.axis = .vertical
        stack.spacing = Theme.spacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        let content = scrollView.contentLayoutGuide
        let frame = scrollView.frameLayoutGuide
        let inset = Theme.spacing
        // The jar's own headroom already separates it from the large title.
        let topInset: CGFloat = 4
        // Jar, picker and card fill exactly the area between the large title and the floating tab
        // bar: the jar takes whatever the picker and card leave. It never drops below its minimum,
        // so on a small screen or at large Dynamic Type sizes the content scrolls instead.
        let fillsVisibleArea = stack.heightAnchor.constraint(
            equalTo: scrollView.safeAreaLayoutGuide.heightAnchor, constant: -(topInset + inset)
        )
        // Below the labels' compression resistance (750): text is never squeezed to make things fit.
        fillsVisibleArea.priority = .defaultHigh - 1
        jarHolder.setContentHuggingPriority(.defaultLow - 1, for: .vertical)
        // Prefer 320 pt, but iPad Slide Over is 320 pt wide including the margins: shrink there
        // instead of breaking a required constraint.
        let preferredJarWidth = container.widthAnchor.constraint(greaterThanOrEqualToConstant: 320)
        preferredJarWidth.priority = .defaultHigh

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: topInset),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -inset),
            stack.leadingAnchor.constraint(equalTo: frame.leadingAnchor, constant: inset),
            stack.trailingAnchor.constraint(equalTo: frame.trailingAnchor, constant: -inset),

            container.topAnchor.constraint(equalTo: jarHolder.topAnchor),
            container.bottomAnchor.constraint(equalTo: jarHolder.bottomAnchor),
            container.leadingAnchor.constraint(equalTo: jarHolder.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: jarHolder.trailingAnchor),
            preferredJarWidth,
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: JarView.minimumHeight),
            fillsVisibleArea,

            moreBadge.topAnchor.constraint(equalTo: jarHolder.topAnchor, constant: 8),
            moreBadge.trailingAnchor.constraint(equalTo: jarHolder.trailingAnchor, constant: -8),

            picker.topAnchor.constraint(equalTo: pickerCard.topAnchor, constant: inset),
            picker.bottomAnchor.constraint(equalTo: pickerCard.bottomAnchor, constant: -inset),
            picker.leadingAnchor.constraint(equalTo: pickerCard.leadingAnchor, constant: inset),
            picker.trailingAnchor.constraint(equalTo: pickerCard.trailingAnchor, constant: -inset),
        ])
    }
}
