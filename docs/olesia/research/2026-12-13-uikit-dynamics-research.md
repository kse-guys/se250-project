# Research: mood jar UIKit APIs (iOS 18 target, Xcode 26.5, default MainActor)

Date: 2026-12-13. Signatures were checked against the iOS 26.5 SDK headers and Apple documentation. The snippets were typechecked with `swiftc -typecheck -target arm64-apple-ios18.0-simulator -default-isolation MainActor` in Swift 5 and Swift 6 modes; they have not been run. Items marked **[unverified]** are not documented by Apple.

## Decisions this research drives

1. **Jar collisions use line segments** (`addBoundary(withIdentifier:from:to:)`): left wall, short bottom segments, right wall, open top. A single open or concave `UIBezierPath` boundary is treated as closed **[unverified: Stack Overflow 29043415, 71834563]**. Prototype first. Apple: "ensure that its bounds do not intersect any collision boundaries", so balls spawn above the jar mouth. All balls go in **one** `UICollisionBehavior` (items collide only within the same behavior).
2. **Ball view:** `override var collisionBoundsType: UIDynamicItemCollisionBoundsType { .ellipse }` (the `override` is required in a UIView subclass). `UIDynamicItemBehavior` settings: elasticity ≈ 0.35, friction ≈ 0.2, resistance ≈ 0.4 (also reduces tunnelling), `allowsRotation = false` (otherwise the animator rotates the highlight).
3. **Settling:** the animator pauses by itself when items rest; `UIDynamicAnimatorDelegate.dynamicAnimatorDidPause`. Tilt updates resume it constantly, so apply a dead-band (change > ~0.05) or a low-pass filter.
4. **Removing a ball:** `removeItem` from every behavior, then `removeFromSuperview()`.
5. **Memory:** `UIDynamicBehavior.action` runs every frame and is retained, so it needs `[weak self]`. `delegate` and `collisionDelegate` are weak. Whether the animator holds its reference view strongly is undocumented. Create it lazily after the view exists.
6. **Resize:** recompute the boundaries in layout when the bounds change, then call `updateItem(usingCurrentState:)` for moved balls.
7. **Tilt:** use `CMMotionManager.startDeviceMotionUpdates(to: .main)` and read `gravity`, with only one manager per app. In portrait, gravity = `CGVector(dx: g.x, dy: -g.y)`. Always use `.main` (Swift 6 runtime isolation checks). Stop updates in `viewWillDisappear`. No permission is needed: `NSMotionUsageDescription` does not list CMMotionManager, and Apple DTS agrees. Motion is unavailable in the Simulator **[unverified]**, so guard on `isDeviceMotionAvailable`.
8. **Reduce Motion:** read `UIAccessibility.isReduceMotionEnabled` and observe `reduceMotionStatusDidChangeNotification`. The typed iOS 26 message is unavailable with an iOS 18 target. When it is on: no physics, no shimmer, no tilt.
9. **Haptics:** prefer the iOS 17.5+ initialisers `UIImpactFeedbackGenerator(style:view:)`, `UINotificationFeedbackGenerator(view:)` and `UISelectionFeedbackGenerator(view:)`. Call `prepare()` ahead of time. Throttle impacts during pile-ups.
10. **Glossy ball:** `CAGradientLayer.type = .radial`. The ellipse is centred at `startPoint` with half-size `endPoint - startPoint`, in unit coordinates. A highlight around `start (0.35, 0.3)` / `end (1.1, 1.1)` looks right. For the shimmer, animate `locations` with `CABasicAnimation`, and re-add it in `didMoveToWindow`.
11. **Dark Mode in layers:** `CGColor` does not update itself. Resolve the colors in `layoutSubviews` (iOS 18 automatic trait tracking) or with `registerForTraitChanges(UITraitCollection.systemTraitsAffectingColorAppearance)`. `traitCollectionDidChange` has been deprecated since iOS 17.
12. **Sheet:** `sheetPresentationController.detents`, plus `isModalInPresentation = hasChanges` and `presentationControllerDidAttemptToDismiss` for the "Discard changes?" prompt. Set the delegate before `present`. An action sheet on iPad needs a `sourceView`.
13. **Keyboard:** pin the note's bottom to `view.keyboardLayoutGuide.topAnchor` (iOS 15). Don't wrap a `UITextView` in a scroll view.

## Sources

- https://developer.apple.com/documentation/uikit/uicollisionbehavior
- https://developer.apple.com/documentation/uikit/uidynamicanimator
- https://developer.apple.com/documentation/uikit/uidynamicitem/collisionboundstype
- https://developer.apple.com/documentation/uikit/uidynamicitembehavior
- https://developer.apple.com/documentation/uikit/uidynamicbehavior/action
- https://developer.apple.com/documentation/coremotion/cmmotionmanager
- https://developer.apple.com/documentation/bundleresources/information-property-list/nsmotionusagedescription
- https://developer.apple.com/documentation/uikit/uiaccessibility/isreducemotionenabled
- https://developer.apple.com/documentation/uikit/uifeedbackgenerator/init(view:)
- https://developer.apple.com/documentation/quartzcore/cagradientlayer/startpoint
- https://developer.apple.com/documentation/uikit/automatic-trait-tracking
- https://developer.apple.com/documentation/uikit/uisheetpresentationcontroller
- https://developer.apple.com/documentation/uikit/uiadaptivepresentationcontrollerdelegate/presentationcontrollerdidattempttodismiss(_:)
- https://developer.apple.com/documentation/uikit/uiview/keyboardlayoutguide
- https://stackoverflow.com/questions/29043415/uicollisionbehavior-treats-open-path-as-closed
