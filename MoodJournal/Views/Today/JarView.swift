import UIKit

/// The glass jar with today's mood balls (ADR 006).
///
/// New balls spawn above the mouth and fall under UIKit Dynamics: gravity, one collision behavior
/// for every ball plus the jar's wall segments, and one item behavior for bounce and friction.
/// Physics starts with the first dropped ball; a bulk re-place (`setBalls`) or the Reduce Motion
/// path stops it and puts balls at resting slots with a short fade instead.
/// Resting balls shimmer; falling balls and every ball under Reduce Motion do not.
final class JarView: UIView, MoodContainerView, UIDynamicAnimatorDelegate {
    static let ballDiameter: CGFloat = MoodBallView.Size.medium.diameter
    static let animationDuration: TimeInterval = 0.25
    /// The height at which a full jar (24 balls of 44 pt, the cap) settles below the rim when the
    /// view is at least 320 pt wide. Measured by `testFullJarSettlesBelowRimAtMinimumHeight`;
    /// at 300 pt a random pile of 24 sticks out of the mouth. The screen pins the jar to this.
    static let minimumHeight: CGFloat = 340
    /// A pile of circles never fully stops in UIKit Dynamics (sub-pixel jitter with speed spikes),
    /// so the animator would never pause. When no ball drifts more than `restDrift` from where it
    /// was over `restDuration`, or `maxSettleTime` has passed since the pile was last disturbed,
    /// the physics is switched off and the pile freezes where it lies.
    static let restDrift: CGFloat = 2
    static let restDuration: TimeInterval = 0.4
    static let maxSettleTime: TimeInterval = 5

    /// Live balls by entry id. A ball that is shrinking away is no longer listed.
    private(set) var ballViews: [UUID: MoodBallView] = [:]
    private(set) var geometry: JarGeometry
    /// `true` while the animator has behaviors, that is after a ball was dropped with physics.
    var isPhysicsActive: Bool { animator?.behaviors.isEmpty == false }
    var gravityDirection: CGVector { gravity.gravityDirection }

    /// Test hooks: the animator paused because every ball rests; a removed ball left the view.
    var onSettle: (() -> Void)?
    var onBallRemoved: ((UUID) -> Void)?
    /// A value in -1...1 that decides each drop's sideways nudge. Injected by tests for determinism.
    var randomUnit: () -> CGFloat = { .random(in: -1...1) }
    /// `true` (standalone use): the jar labels itself from the balls it shows. A screen that knows
    /// more than the jar (Today's hidden "+N") sets `false` and stays the only writer of the label.
    var ownsAccessibilityLabel = true

    private var order: [UUID] = []                  // oldest first, for slots and VoiceOver
    private var animator: UIDynamicAnimator?
    private let gravity = UIGravityBehavior()
    private let collision = UICollisionBehavior()
    private let ballPhysics = UIDynamicItemBehavior()
    private var tilt = CGVector(dx: 0, dy: 1)
    /// Ball centres at the start of the current rest window, and when it started.
    private var restAnchor: (time: TimeInterval, centers: [ObjectIdentifier: CGPoint])?
    private var disturbedAt: TimeInterval?
    private var isFreezeScheduled = false
    /// Bumped whenever the pile is disturbed (drop, removal, restart); a pending freeze from an
    /// older generation is dropped, so a just-dropped ball never freezes in mid-air.
    private var physicsGeneration = 0
    private var laidOutBounds: CGRect = .zero
    /// The flag from the last `apply(_:reduceMotion:)`; `setBalls` has none of its own.
    private var reduceMotion = false

    private let glassLayer = CAShapeLayer()       // behind the balls
    private let frontView = UIView()              // in front of the balls: outline, rim, shine
    private let outlineLayer = CAShapeLayer()
    private let rimLayer = CAShapeLayer()
    private let shineLayer = CAShapeLayer()

    /// A pale blue glass with a blue lid band and a bright shine, as in the presentation's jar.
    private static let glassColor = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x9CC0FF).withAlphaComponent(0.08)
            : UIColor(hex: 0xE6EEFC).withAlphaComponent(0.95)
    }
    private static let outlineColor = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x9CC0FF).withAlphaComponent(0.45) : UIColor(hex: 0xA9BFE6)
    }
    private static let rimColor = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x5B8DEF).withAlphaComponent(0.9)
            : UIColor(hex: 0x2F6FDE).withAlphaComponent(0.9)
    }
    private static let shineColor = UIColor { traits in
        UIColor.white.withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.12 : 0.95)
    }

    override init(frame: CGRect) {
        geometry = JarGeometry(bounds: CGRect(origin: .zero, size: frame.size))
        super.init(frame: frame)

        ballPhysics.elasticity = 0.35
        ballPhysics.friction = 0.2
        ballPhysics.resistance = 0.4
        ballPhysics.allowsRotation = false
        gravity.action = { [weak self] in self?.checkForRest() }

        glassLayer.lineWidth = 0
        layer.addSublayer(glassLayer)

        frontView.isUserInteractionEnabled = false
        addSubview(frontView)
        outlineLayer.fillColor = nil
        outlineLayer.lineWidth = 3.5
        outlineLayer.lineCap = .round
        frontView.layer.addSublayer(outlineLayer)
        frontView.layer.addSublayer(rimLayer)
        frontView.layer.addSublayer(shineLayer)

        isAccessibilityElement = true
        accessibilityIdentifier = "today.jar"
        updateAccessibilityLabel()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    // MARK: - MoodContainerView

    func apply(_ update: JarUpdate, reduceMotion: Bool) {
        self.reduceMotion = reduceMotion
        defer { updateShimmer() }
        if update.isInitial {
            // The caller follows with setBalls(_:) and the full current set.
            finishRunningAnimations()
            return
        }
        for id in update.removed {
            removeBall(id, reduceMotion: reduceMotion)
        }
        if !update.removed.isEmpty {
            refillGaps(reduceMotion: reduceMotion)
        }
        for ball in update.changed {
            change(ball)
        }
        for ball in update.inserted {
            if ballViews[ball.id] != nil {
                change(ball)   // defensive: a known id is a change, never a second ball
            } else {
                insert(ball, reduceMotion: reduceMotion)
            }
        }
        updateAccessibilityLabel()
    }

    func setBalls(_ balls: [JarBall]) {
        finishRunningAnimations()
        let oldViews = Array(ballViews.values)
        ballViews = [:]
        order = []
        UIView.transition(with: self, duration: Self.animationDuration,
                          options: [.transitionCrossDissolve, .allowUserInteraction]) {
            oldViews.forEach { $0.removeFromSuperview() }
            for (index, ball) in balls.enumerated() {
                self.makeBallView(ball).center = self.restingSlot(index)
            }
        }
        updateAccessibilityLabel()
        updateShimmer()
    }

    func setTilt(_ deviceGravity: CGVector) {
        // Roll sideways a little, but always pull towards the floor: the mouth is open.
        let direction = CGVector(dx: max(-0.6, min(0.6, deviceGravity.dx)), dy: 1)
        guard abs(direction.dx - tilt.dx) > 0.05 else { return }   // dead-band lets the pile rest
        tilt = direction
        gravity.gravityDirection = direction
        if !isPhysicsActive, !ballViews.isEmpty, !bounds.isEmpty {
            startPhysics()   // a frozen pile rolls again
        }
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        frontView.frame = bounds
        if bounds != laidOutBounds {
            let old = geometry
            let wasEmpty = laidOutBounds.isEmpty
            laidOutBounds = bounds
            geometry = JarGeometry(bounds: bounds)
            updatePaths()
            if wasEmpty {
                for (index, id) in order.enumerated() {
                    ballViews[id]?.center = restingSlot(index)
                }
            } else {
                // Keep the pile on the floor where the jar moved, then fix balls left outside.
                let dx = geometry.body.midX - old.body.midX
                let dy = geometry.body.maxY - old.body.maxY
                for view in ballViews.values {
                    view.center = CGPoint(x: view.center.x + dx, y: view.center.y + dy)
                }
                parkStrayBalls()
            }
            if isPhysicsActive {
                rebuildBoundaries()
                for view in ballViews.values {
                    animator?.updateItem(usingCurrentState: view)
                }
            }
        }
        // CGColors don't follow the appearance; iOS 18 re-runs layout when it changes.
        glassLayer.fillColor = Self.glassColor.resolvedColor(with: traitCollection).cgColor
        outlineLayer.strokeColor = Self.outlineColor.resolvedColor(with: traitCollection).cgColor
        rimLayer.fillColor = Self.rimColor.resolvedColor(with: traitCollection).cgColor
        shineLayer.fillColor = Self.shineColor.resolvedColor(with: traitCollection).cgColor
    }

    private func updatePaths() {
        let outline = jarOutline()
        outlineLayer.path = outline.cgPath
        // The same open outline, filled, is the glass: filling closes it across the neck.
        glassLayer.path = outline.cgPath

        // The lid sits on the neck; new balls appear from under it.
        rimLayer.path = UIBezierPath(roundedRect: geometry.lid, cornerRadius: 9).cgPath

        // A tall shine stripe down the left of the glass, clear of the shoulder and the floor.
        let body = geometry.body
        let shineTop = body.minY + body.height * 0.12
        let shineHeight = max(0, body.height * 0.4)
        shineLayer.path = UIBezierPath(
            roundedRect: CGRect(x: body.minX + 14, y: shineTop, width: 9, height: shineHeight),
            cornerRadius: 4.5
        ).cgPath
    }

    /// The glass, open at the top: down the neck, out along a rounded shoulder, down the side,
    /// round the bottom corners and back up the other side.
    private func jarOutline() -> UIBezierPath {
        let body = geometry.body, neck = geometry.neck, radius = geometry.cornerRadius
        let shoulderY = body.minY
        let path = UIBezierPath()
        path.move(to: CGPoint(x: neck.minX, y: neck.minY))
        path.addLine(to: CGPoint(x: neck.minX, y: neck.maxY))
        path.addQuadCurve(to: CGPoint(x: body.minX, y: shoulderY), controlPoint: CGPoint(x: body.minX, y: neck.maxY))
        path.addLine(to: CGPoint(x: body.minX, y: body.maxY - radius))
        path.addArc(withCenter: CGPoint(x: body.minX + radius, y: body.maxY - radius), radius: radius,
                    startAngle: .pi, endAngle: .pi / 2, clockwise: false)
        path.addLine(to: CGPoint(x: body.maxX - radius, y: body.maxY))
        path.addArc(withCenter: CGPoint(x: body.maxX - radius, y: body.maxY - radius), radius: radius,
                    startAngle: .pi / 2, endAngle: 0, clockwise: false)
        path.addLine(to: CGPoint(x: body.maxX, y: shoulderY))
        path.addQuadCurve(to: CGPoint(x: neck.maxX, y: neck.maxY), controlPoint: CGPoint(x: body.maxX, y: neck.maxY))
        path.addLine(to: CGPoint(x: neck.maxX, y: neck.minY))
        return path
    }

    // MARK: - Balls

    @discardableResult
    private func makeBallView(_ ball: JarBall) -> MoodBallView {
        let view = MoodBallView(mood: ball.mood, size: .medium)
        insertSubview(view, belowSubview: frontView)
        ballViews[ball.id] = view
        order.append(ball.id)
        return view
    }

    private func insert(_ ball: JarBall, reduceMotion: Bool) {
        let view = makeBallView(ball)
        guard !reduceMotion, !bounds.isEmpty else {
            stopPhysics()
            view.center = freeSlot(for: view)
            view.alpha = 0
            UIView.animate(withDuration: Self.animationDuration) { view.alpha = 1 }
            return
        }
        // Without a nudge, balls logged one at a time all spawn in the centre lane and, with no
        // rotation, balance on each other's apex as a perfect tower. A lone drop (first spawn
        // point) goes to a random side; a drop from another lane (several in flight) is nudged
        // towards the middle, so its sideways speed can never carry it over the rim.
        let base = freeSpawnPoint(for: view)
        let unit = randomUnit()
        let isLoneDrop = base == geometry.spawnPoint(index: 0, ballDiameter: Self.ballDiameter)
        let direction: CGFloat = isLoneDrop
            ? (unit < 0 ? -1 : 1)
            : (base.x > geometry.body.midX ? -1 : 1)
        let strength = min(1, abs(unit))
        view.center = nudged(base, for: view, by: direction * (0.15 + 0.2 * strength) * Self.ballDiameter)
        wakePhysics()
        if isPhysicsActive {
            addToPhysics(view)
        } else {
            startPhysics()   // adds every live ball, the new one included
        }
        ballPhysics.addLinearVelocity(CGPoint(x: direction * (40 + 40 * strength), y: 0), for: view)
    }

    /// A spawn point shifted sideways by `offset`, kept clear of the walls; if the shifted point
    /// would overlap another ball still above the mouth, the unshifted one is used.
    private func nudged(_ base: CGPoint, for view: MoodBallView, by offset: CGFloat) -> CGPoint {
        let margin = JarGeometry.glassThickness + Self.ballDiameter / 2 + 1
        let x = min(max(base.x + offset, geometry.body.minX + margin), geometry.body.maxX - margin)
        let nudged = CGPoint(x: x, y: base.y)
        let isFree = ballViews.values.allSatisfy { other in
            other === view || hypot(other.center.x - nudged.x, other.center.y - nudged.y) >= Self.ballDiameter
        }
        return isFree ? nudged : base
    }

    private func removeBall(_ id: UUID, reduceMotion: Bool) {
        guard let view = ballViews.removeValue(forKey: id) else { return }
        order.removeAll { $0 == id }
        // Out of every behavior first, so the animator stops driving it and the others settle.
        removeFromPhysics(view)
        UIView.animate(withDuration: Self.animationDuration, delay: 0, options: [.beginFromCurrentState]) {
            view.alpha = 0
            if !reduceMotion {
                view.transform = CGAffineTransform(scaleX: 0.1, y: 0.1)
            }
        } completion: { [weak self] _ in
            view.removeFromSuperview()
            self?.onBallRemoved?(id)
        }
    }

    /// Balls that rested on a removed one must not hang over the hole: physics lets them fall,
    /// and Reduce Motion re-places them at their resting slots with a cross-fade.
    private func refillGaps(reduceMotion: Bool) {
        guard !ballViews.isEmpty, !bounds.isEmpty else { return }
        if reduceMotion {
            stopPhysics()
            UIView.transition(with: self, duration: Self.animationDuration,
                              options: [.transitionCrossDissolve, .allowUserInteraction]) {
                for (index, id) in self.order.enumerated() {
                    self.ballViews[id]?.center = self.restingSlot(index)
                }
            }
        } else if isPhysicsActive {
            wakePhysics()
        } else {
            startPhysics()
        }
    }

    private func change(_ ball: JarBall) {
        guard let view = ballViews[ball.id], view.mood != ball.mood else { return }
        UIView.transition(with: view, duration: Self.animationDuration,
                          options: [.transitionCrossDissolve, .allowUserInteraction]) {
            view.mood = ball.mood
            view.layoutIfNeeded()
        }
    }

    /// Ends drops, shrinks and cross-fades at once; shrinking balls leave in their completion.
    private func finishRunningAnimations() {
        stopPhysics()
        for case let view as MoodBallView in subviews {
            view.layer.removeAllAnimations()
        }
    }

    private func restingSlot(_ index: Int) -> CGPoint {
        geometry.restingSlot(index: index, ballDiameter: Self.ballDiameter)
    }

    /// The first resting slot no other live ball occupies.
    private func freeSlot(for view: MoodBallView) -> CGPoint {
        firstFree(for: view, limit: ballViews.count + 24) { restingSlot($0) }
    }

    /// The first spawn point above the mouth that no other ball still occupies.
    private func freeSpawnPoint(for view: MoodBallView) -> CGPoint {
        firstFree(for: view, limit: ballViews.count + 1) {
            geometry.spawnPoint(index: $0, ballDiameter: Self.ballDiameter)
        }
    }

    private func firstFree(for view: MoodBallView, limit: Int, candidate: (Int) -> CGPoint) -> CGPoint {
        let minimumDistance = Self.ballDiameter * 0.95
        for index in 0..<limit {
            let point = candidate(index)
            let isFree = ballViews.values.allSatisfy { other in
                other === view || hypot(other.center.x - point.x, other.center.y - point.y) >= minimumDistance
            }
            if isFree { return point }
        }
        return candidate(limit)
    }

    /// Moves balls that ended up outside the glass (a resize, physics stopped mid-drop) to free slots.
    private func parkStrayBalls() {
        let radius = Self.ballDiameter / 2
        let inside = geometry.body.insetBy(dx: radius - 1, dy: radius - 1)
        for id in order {
            guard let view = ballViews[id], !inside.contains(view.center) else { continue }
            view.center = freeSlot(for: view)
        }
    }

    // MARK: - Physics

    private func startPhysics() {
        let animator = self.animator ?? {
            let made = UIDynamicAnimator(referenceView: self)
            made.delegate = self
            self.animator = made
            return made
        }()
        rebuildBoundaries()
        wakePhysics()
        gravity.gravityDirection = tilt
        for view in ballViews.values {
            addToPhysics(view)
        }
        animator.addBehavior(gravity)
        animator.addBehavior(collision)
        animator.addBehavior(ballPhysics)
        updateShimmer()
    }

    /// Takes every ball out of the physics. Balls stopped mid-drop are parked in free slots,
    /// except when the pile froze at rest: then every ball is supported where it lies.
    private func stopPhysics(parkingStrays: Bool = true) {
        guard let animator, isPhysicsActive else { return }
        // Only live balls are ever in the behaviors: a removed ball leaves them at once.
        for view in ballViews.values {
            removeFromPhysics(view)
        }
        animator.removeAllBehaviors()
        if parkingStrays {
            parkStrayBalls()
        } else {
            // A frozen pile keeps the solver's last small overlap with the glass; undo it.
            for view in ballViews.values {
                view.center = geometry.pushedClear(of: view.center, radius: Self.ballDiameter / 2)
            }
        }
        updateShimmer()
    }

    /// Only a resting pile shimmers, and never under Reduce Motion.
    private func updateShimmer() {
        let on = !reduceMotion && !isPhysicsActive
        for view in ballViews.values {
            view.setShimmering(on)
        }
    }

    /// Runs every animator step (gravity's `action`).
    private func checkForRest() {
        guard let animator, !isFreezeScheduled else { return }
        let now = animator.elapsedTime
        let start = disturbedAt ?? now
        disturbedAt = start
        if now - start >= Self.maxSettleTime {
            scheduleFreeze()   // guaranteed pause even if the solver keeps jittering
            return
        }
        let centers = Dictionary(uniqueKeysWithValues: ballViews.values.map { (ObjectIdentifier($0), $0.center) })
        guard let anchor = restAnchor, anchor.centers.count == centers.count,
              centers.allSatisfy({ id, center in
                  guard let old = anchor.centers[id] else { return false }
                  return hypot(center.x - old.x, center.y - old.y) <= Self.restDrift
              })
        else {
            restAnchor = (now, centers)   // something moved: start a new rest window
            return
        }
        if now - anchor.time >= Self.restDuration {
            scheduleFreeze()
        }
    }

    /// Freezes the pile on the next main-queue turn: behaviors are not changed inside the
    /// animator's own step. Internal for tests.
    func scheduleFreeze() {
        isFreezeScheduled = true
        let generation = physicsGeneration
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            isFreezeScheduled = false
            guard generation == physicsGeneration else { return }   // disturbed since: keep falling
            stopPhysics(parkingStrays: false)   // no behaviors left, so the animator pauses
        }
    }

    /// The pile changed: restart the rest timer and cancel any pending freeze.
    private func wakePhysics() {
        restAnchor = nil
        disturbedAt = nil
        physicsGeneration += 1
    }

    private func addToPhysics(_ view: MoodBallView) {
        gravity.addItem(view)
        collision.addItem(view)
        ballPhysics.addItem(view)
    }

    private func removeFromPhysics(_ view: MoodBallView) {
        gravity.removeItem(view)
        collision.removeItem(view)
        ballPhysics.removeItem(view)
    }

    /// The jar's wall segments (open top), plus the view's sides and floor as a safety net so a
    /// ball pushed over the rim stays visible instead of falling forever.
    private func rebuildBoundaries() {
        collision.removeAllBoundaries()
        for segment in geometry.collisionSegments {
            collision.addBoundary(withIdentifier: segment.id as NSString, from: segment.from, to: segment.to)
        }
        let edges = bounds
        collision.addBoundary(withIdentifier: "view-left" as NSString,
                              from: CGPoint(x: edges.minX, y: -10 * edges.height), to: CGPoint(x: edges.minX, y: edges.maxY))
        collision.addBoundary(withIdentifier: "view-floor" as NSString,
                              from: CGPoint(x: edges.minX, y: edges.maxY), to: CGPoint(x: edges.maxX, y: edges.maxY))
        collision.addBoundary(withIdentifier: "view-right" as NSString,
                              from: CGPoint(x: edges.maxX, y: edges.maxY), to: CGPoint(x: edges.maxX, y: -10 * edges.height))
    }

    // MARK: - UIDynamicAnimatorDelegate

    func dynamicAnimatorDidPause(_ animator: UIDynamicAnimator) {
        onSettle?()
    }

    // MARK: - Accessibility

    private func updateAccessibilityLabel() {
        guard ownsAccessibilityLabel else { return }
        let moods = order.compactMap { ballViews[$0]?.mood.title }
        switch moods.count {
        case 0: accessibilityLabel = "Today, no entries yet"
        case 1: accessibilityLabel = "Today, 1 entry: \(moods[0])"
        default: accessibilityLabel = "Today, \(moods.count) entries: \(moods.joined(separator: ", "))"
        }
    }
}
