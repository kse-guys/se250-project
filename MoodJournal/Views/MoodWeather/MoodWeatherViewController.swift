import Combine
import UIKit

/// Six swipeable weather pages over a continuously blended background (ADR 015), a selector row
/// and the "Mood by temperature" chart.
final class MoodWeatherViewController: UIViewController {
    private let viewModel: MoodWeatherViewModel
    private let motion: MotionPreferences
    private var cancellables = Set<AnyCancellable>()
    private var pendingInitialScroll = false
    private var didScrollToInitial = false
    private var isDisappeared = false
    private var renderedPages: [WeatherSummary] = []

    private let layout = UICollectionViewFlowLayout()
    private(set) lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
    let selectorView = WeatherSelectorView()
    let chartView = TemperatureChartView()
    let headlineLabel = UILabel()
    let emptyLabel = UILabel()
    let errorLabel = UILabel()
    let loadingIndicator = UIActivityIndicatorView(style: .large)
    private let chartCard = UIView()
    static let minimumPagerHeight: CGFloat = 320

    init(viewModel: MoodWeatherViewModel, motion: MotionPreferences) {
        self.viewModel = viewModel
        self.motion = motion
        super.init(nibName: nil, bundle: nil)
        title = "Mood & Weather"
        navigationItem.largeTitleDisplayMode = .never
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit { Lifecycle.logDeinit(self) }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        buildViews()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.updateBackground()
        }
        viewModel.$state
            .sink { [weak self] state in self?.render(state) }
            .store(in: &cancellables)
        motion.changes
            .sink { [weak self] _ in self?.updateAnimations() }
            .store(in: &cancellables)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // The pager sits inside the outer scroll view, whose own layout pass sizes it; run it now.
        collectionView.superview?.layoutIfNeeded()
        let size = collectionView.bounds.size
        if size.width > 0, size.height > 0, layout.itemSize != size {
            layout.itemSize = size
            if didScrollToInitial { realignToSelectedPage(width: size.width) }
        }
        performInitialScrollIfNeeded()
    }

    /// After a rotation or resize the old offset lands between pages; snap back to the selected one.
    private func realignToSelectedPage(width: CGFloat) {
        layout.invalidateLayout()
        collectionView.layoutIfNeeded()
        collectionView.contentOffset.x = CGFloat(viewModel.state.selectedIndex) * width
        updateBackground()
        updateAnimations()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        isDisappeared = false
        updateAnimations()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        isDisappeared = true
        for cell in collectionView.visibleCells.compactMap({ $0 as? WeatherPageCell }) {
            cell.setAnimating(false, reduceMotion: motion.isReduceMotionEnabled)
        }
    }

    // MARK: - State

    private func render(_ state: MoodWeatherState) {
        let hasError = state.errorMessage != nil
        let showsPages = !state.isLoading && !state.isEmpty && !hasError
        loadingIndicator.isHidden = !state.isLoading
        if state.isLoading { loadingIndicator.startAnimating() } else { loadingIndicator.stopAnimating() }
        emptyLabel.isHidden = state.isLoading || !state.isEmpty || hasError
        errorLabel.isHidden = state.isLoading || !hasError
        errorLabel.text = state.errorMessage
        collectionView.isHidden = !showsPages
        selectorView.isHidden = !showsPages
        chartCard.isHidden = !showsPages
        headlineLabel.isHidden = !showsPages || state.headline == nil
        headlineLabel.text = state.headline

        if state.pages != renderedPages {
            renderedPages = state.pages
            selectorView.configure(pages: state.pages)
            collectionView.reloadData()
        }
        chartView.render(state.curve)
        if showsPages, !didScrollToInitial { pendingInitialScroll = true }
        collectionView.layoutIfNeeded()
        performInitialScrollIfNeeded()
        updateBackground()
        updateAnimations()
    }

    private func performInitialScrollIfNeeded() {
        guard pendingInitialScroll, collectionView.bounds.width > 0 else { return }
        collectionView.layoutIfNeeded()
        let width = collectionView.bounds.width
        guard collectionView.contentSize.width >= width * CGFloat(viewModel.state.pages.count) else { return }
        pendingInitialScroll = false
        didScrollToInitial = true
        collectionView.contentOffset = CGPoint(x: width * CGFloat(viewModel.state.selectedIndex), y: 0)
        updateBackground()
        updateAnimations()
    }

    // MARK: - Paging

    private var lastIndex: Int { MoodWeatherCalculator.order.count - 1 }

    private var progress: CGFloat {
        let width = collectionView.bounds.width
        guard width > 0 else { return CGFloat(viewModel.state.selectedIndex) }
        return min(max(collectionView.contentOffset.x / width, 0), CGFloat(lastIndex))
    }

    private var currentPage: Int { Int(progress.rounded()) }

    private func updateBackground() {
        guard !collectionView.isHidden else {
            view.backgroundColor = Theme.background
            return
        }
        let progress = progress
        let lower = Int(progress.rounded(.down))
        let upper = min(lower + 1, lastIndex)
        let order = MoodWeatherCalculator.order
        let mixed = blend(
            WeatherStyle.rgba(order[lower], traits: traitCollection),
            WeatherStyle.rgba(order[upper], traits: traitCollection),
            t: Double(progress - CGFloat(lower))
        )
        view.backgroundColor = UIColor(red: mixed.r, green: mixed.g, blue: mixed.b, alpha: mixed.a)

        let tint = WeatherStyle.textColor(order[currentPage])
        headlineLabel.textColor = tint
        selectorView.tintColor = tint
        selectorView.setHighlight(index: currentPage)
    }

    private func updateAnimations() {
        let reduce = motion.isReduceMotionEnabled
        for cell in collectionView.visibleCells.compactMap({ $0 as? WeatherPageCell }) {
            guard let item = collectionView.indexPath(for: cell)?.item else { continue }
            cell.setAnimating(!isDisappeared && item == currentPage, reduceMotion: reduce)
        }
    }

    private func settle() {
        viewModel.select(index: currentPage)
        updateAnimations()
    }

    // MARK: - Views

    private func buildViews() {
        headlineLabel.font = UIFontMetrics(forTextStyle: .title3).scaledFont(for: .systemFont(ofSize: 20, weight: .semibold))
        headlineLabel.adjustsFontForContentSizeCategory = true
        headlineLabel.numberOfLines = 0
        headlineLabel.textAlignment = .center
        headlineLabel.accessibilityIdentifier = "moodWeather.headline"

        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        collectionView.isPagingEnabled = true
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(WeatherPageCell.self, forCellWithReuseIdentifier: WeatherPageCell.reuseIdentifier)

        selectorView.onSelect = { [weak self] index in self?.selectPage(index) }

        chartCard.backgroundColor = Theme.card
        chartCard.layer.cornerRadius = Theme.cornerRadius
        let cardTitle = UILabel()
        cardTitle.text = "Mood by temperature"
        cardTitle.font = .preferredFont(forTextStyle: .headline)
        cardTitle.adjustsFontForContentSizeCategory = true
        cardTitle.numberOfLines = 0
        cardTitle.accessibilityTraits = .header
        chartView.accessibilityIdentifier = "moodWeather.chart"

        emptyLabel.text = "Mood & Weather fills in as you log moods. Weather is added automatically when location access is allowed."
        emptyLabel.font = .preferredFont(forTextStyle: .body)
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.numberOfLines = 0
        emptyLabel.textAlignment = .center
        emptyLabel.accessibilityIdentifier = "moodWeather.empty"
        errorLabel.font = .preferredFont(forTextStyle: .body)
        errorLabel.adjustsFontForContentSizeCategory = true
        errorLabel.textColor = .secondaryLabel
        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center
        errorLabel.isHidden = true
        errorLabel.accessibilityIdentifier = "moodWeather.error"
        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.accessibilityIdentifier = "moodWeather.loading"

        let scrollView = UIScrollView()
        let content = UIView()
        scrollView.alwaysBounceVertical = false
        for item in [scrollView, emptyLabel, errorLabel, loadingIndicator] {
            item.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(item)
        }
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)
        for item in [headlineLabel, collectionView, selectorView, chartCard] {
            item.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(item)
        }
        [cardTitle, chartView].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; chartCard.addSubview($0) }

        // The pager keeps at least `minimumPagerHeight` (and about 45% of the screen when there is room);
        // everything else scrolls, so small phones and large Dynamic Type never squeeze the pages.
        let pagerProportion = collectionView.heightAnchor.constraint(
            equalTo: scrollView.frameLayoutGuide.heightAnchor, multiplier: 0.45
        )
        pagerProportion.priority = .defaultHigh
        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            headlineLabel.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            headlineLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            headlineLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            collectionView.topAnchor.constraint(equalTo: headlineLabel.bottomAnchor, constant: 8),
            collectionView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            collectionView.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.minimumPagerHeight),
            pagerProportion,
            selectorView.topAnchor.constraint(equalTo: collectionView.bottomAnchor, constant: 8),
            selectorView.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            selectorView.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            selectorView.heightAnchor.constraint(equalToConstant: 64),
            chartCard.topAnchor.constraint(equalTo: selectorView.bottomAnchor, constant: 12),
            chartCard.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            chartCard.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            chartCard.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24),
            cardTitle.topAnchor.constraint(equalTo: chartCard.topAnchor, constant: 16),
            cardTitle.leadingAnchor.constraint(equalTo: chartCard.leadingAnchor, constant: 16),
            cardTitle.trailingAnchor.constraint(equalTo: chartCard.trailingAnchor, constant: -16),
            chartView.topAnchor.constraint(equalTo: cardTitle.bottomAnchor, constant: 8),
            chartView.leadingAnchor.constraint(equalTo: chartCard.leadingAnchor, constant: 8),
            chartView.trailingAnchor.constraint(equalTo: chartCard.trailingAnchor, constant: -8),
            chartView.heightAnchor.constraint(equalToConstant: 160),
            chartView.bottomAnchor.constraint(equalTo: chartCard.bottomAnchor, constant: -8),
            emptyLabel.centerYAnchor.constraint(equalTo: guide.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 32),
            emptyLabel.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -32),
            errorLabel.centerYAnchor.constraint(equalTo: guide.centerYAnchor),
            errorLabel.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 32),
            errorLabel.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -32),
            loadingIndicator.centerXAnchor.constraint(equalTo: guide.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: guide.centerYAnchor),
        ])
    }

    private func selectPage(_ index: Int) {
        collectionView.scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredHorizontally, animated: true)
        viewModel.select(index: index)
    }
}

// MARK: - UICollectionView

extension MoodWeatherViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        viewModel.state.pages.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: WeatherPageCell.reuseIdentifier, for: indexPath
        )
        (cell as? WeatherPageCell)?.configure(viewModel.state.pages[indexPath.item])
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        (cell as? WeatherPageCell)?.setAnimating(indexPath.item == currentPage, reduceMotion: motion.isReduceMotionEnabled)
    }

    func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        // A recycled cell may already show another page; only stop cells that left the screen.
        if let shown = collectionView.indexPath(for: cell), shown != indexPath { return }
        (cell as? WeatherPageCell)?.setAnimating(false, reduceMotion: motion.isReduceMotionEnabled)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        updateBackground()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { settle() }   // a slow drag that stops on a page never decelerates
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        settle()
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        settle()
    }
}
