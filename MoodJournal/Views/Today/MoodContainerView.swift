import UIKit

/// The theme seam (ADR 006, Strategy): a view that shows today's mood balls. `JarView` is the
/// first implementation; a seasonal theme (for example a winter tree) would be another. The
/// composition root picks one, and no view model changes.
@MainActor
protocol MoodContainerView: UIView {
    /// Plays one diff: inserted balls arrive, removed ones leave, changed ones take their new mood.
    /// An update with `isInitial == true` only stops running animations; the caller then passes
    /// the full current set to `setBalls(_:)`.
    func apply(_ update: JarUpdate, reduceMotion: Bool)

    /// Replaces every ball with exactly these (oldest first), placed at rest without physics.
    /// Used for the first load and for bulk changes.
    func setBalls(_ balls: [JarBall])

    /// Device gravity (portrait, y down). A no-op for containers without physics.
    func setTilt(_ gravity: CGVector)
}
