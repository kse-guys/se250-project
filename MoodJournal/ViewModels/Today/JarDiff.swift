import Foundation

nonisolated enum JarDiff {
    /// Compares the jar's previous balls with the new ones. `old == nil` means nothing was shown yet.
    static func make(old: [JarBall]?, new: [JarBall]) -> JarUpdate {
        guard let old, !(new.isEmpty && !old.isEmpty) else {
            return JarUpdate(inserted: [], removed: [], changed: [], isInitial: true)
        }
        let oldByID = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        let newIDs = Set(new.map(\.id))

        var update = JarUpdate.none
        for ball in new {
            if let previous = oldByID[ball.id] {
                if previous.mood != ball.mood { update.changed.append(ball) }
            } else {
                update.inserted.append(ball)
            }
        }
        update.removed = old.map(\.id).filter { !newIDs.contains($0) }
        return update
    }
}
