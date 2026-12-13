import Foundation

/// One ball in the jar: a logged mood, identified by its entry id.
nonisolated struct JarBall: Equatable, Identifiable, Sendable {
    let id: UUID
    let mood: MoodLevel
}

/// What the jar must do to go from the old balls to the new ones.
///
/// `isInitial` means "re-place everything from the current state" (first load, day change,
/// remove-all); the lists are empty in that case.
nonisolated struct JarUpdate: Equatable, Sendable {
    var inserted: [JarBall]
    var removed: [UUID]
    var changed: [JarBall]
    var isInitial: Bool

    static let none = JarUpdate(inserted: [], removed: [], changed: [], isInitial: false)

    var isEmpty: Bool {
        inserted.isEmpty && removed.isEmpty && changed.isEmpty && !isInitial
    }

    /// Folds a later update onto this earlier, not yet applied one.
    func merged(with next: JarUpdate) -> JarUpdate {
        if isInitial || next.isInitial {
            return JarUpdate(inserted: [], removed: [], changed: [], isInitial: true)
        }

        var result = JarUpdate.none
        let nextInsertedIDs = Set(next.inserted.map(\.id))
        let nextRemovedIDs = Set(next.removed)
        let nextChanged = Dictionary(next.changed.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        let earlierRemovedIDs = Set(removed)
        let earlierInsertedIDs = Set(inserted.map(\.id))

        // Earlier inserts: a later remove cancels them, a later change updates the mood.
        for ball in inserted where !nextRemovedIDs.contains(ball.id) {
            result.inserted.append(nextChanged[ball.id] ?? ball)
        }
        // Earlier removes stay removed, unless the id was re-added (then it is a change).
        for id in removed {
            if let readded = next.inserted.last(where: { $0.id == id }) {
                result.changed.append(readded)
            } else {
                result.removed.append(id)
            }
        }
        // Earlier changes: a later remove wins, a later change replaces the mood.
        for ball in changed where !earlierInsertedIDs.contains(ball.id) {
            if nextRemovedIDs.contains(ball.id) { continue }
            result.changed.append(nextChanged[ball.id] ?? ball)
        }
        // Later inserts that were not a re-add of an earlier removal.
        for ball in next.inserted where !earlierRemovedIDs.contains(ball.id) {
            result.inserted.append(ball)
        }
        // Later removes of balls this side did not insert (inserted ones cancelled above).
        for id in next.removed where !earlierInsertedIDs.contains(id) && !earlierRemovedIDs.contains(id) {
            result.removed.append(id)
        }
        // Later changes of balls untouched by the earlier update.
        let handled = earlierInsertedIDs.union(changed.map(\.id)).union(earlierRemovedIDs)
        for ball in next.changed where !handled.contains(ball.id) && !nextInsertedIDs.contains(ball.id) {
            result.changed.append(ball)
        }
        return result
    }
}
