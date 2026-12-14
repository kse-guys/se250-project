import UIKit

/// Where the glass jar sits inside its view, and where balls start and rest. Pure values, so it is
/// unit-tested without a window.
///
/// The jar is centred horizontally. Above it there is `headroom` for the balls that spawn above the
/// mouth. The top `lidHeight` of the body is the mouth: a grey rim band the balls fall through.
struct JarGeometry: Equatable {
    static let maxWidth: CGFloat = 230
    static let widthRatio: CGFloat = 0.72
    static let lidHeight: CGFloat = 26
    static let cornerRadius: CGFloat = 46
    /// Room above the body for one spawned ball (44 pt) plus a margin, inside the view's bounds.
    static let headroom: CGFloat = 52
    static let bottomInset: CGFloat = 2
    /// The collision segments run this far inside the drawn outline.
    static let glassThickness: CGFloat = 1.5
    /// The jar's top is drawn in the headroom, as in the presentation's jar: a lid, a short neck and
    /// rounded shoulders that widen to the body. It is drawing only; balls spawn inside the neck and
    /// collide with the body's walls, so the jar's capacity does not change.
    static let neckRatio: CGFloat = 0.72
    static let lidThickness: CGFloat = 20
    static let neckLength: CGFloat = 6

    /// The glass: rounded bottom corners, open top.
    let body: CGRect
    /// The open top band of the body, drawn as the rim (lid band). Balls spawn above `mouth.minY`.
    let mouth: CGRect
    /// The bottom corner radius actually used (smaller for a tiny jar).
    let cornerRadius: CGFloat
    /// The short neck between the lid and the shoulders, above `body`. New balls start inside its width.
    let neck: CGRect
    /// The lid on top of the neck, overhanging it on both sides.
    let lid: CGRect

    init(bounds: CGRect) {
        let width = min(Self.maxWidth, bounds.width * Self.widthRatio)
        let height = max(0, bounds.height - Self.headroom - Self.bottomInset)
        body = CGRect(x: bounds.midX - width / 2, y: bounds.minY + Self.headroom, width: width, height: height)
        mouth = CGRect(x: body.minX, y: body.minY, width: body.width, height: min(Self.lidHeight, height))
        cornerRadius = max(0, min(Self.cornerRadius, width / 2, height / 2))
        let neckWidth = width * Self.neckRatio
        let shoulderHeight = Self.headroom - Self.lidThickness - Self.neckLength - 2
        neck = CGRect(x: body.midX - neckWidth / 2, y: body.minY - shoulderHeight - Self.neckLength,
                      width: neckWidth, height: Self.neckLength)
        lid = CGRect(x: neck.minX - 10, y: neck.minY - Self.lidThickness, width: neckWidth + 20, height: Self.lidThickness)
    }

    /// Line segments the balls collide with: the left wall, two chords for each rounded bottom
    /// corner, the floor, and the right wall. The top stays open. The drawn path is not used,
    /// because `UICollisionBehavior` treats an open path as closed (ADR 006). The segments run
    /// along the inner face of the glass (`glassThickness` inside `body`), which also absorbs the
    /// solver's small resting penetration under a pile.
    var collisionSegments: [(id: String, from: CGPoint, to: CGPoint)] {
        let inner = CGRect(x: body.minX + Self.glassThickness, y: body.minY,
                           width: max(0, body.width - 2 * Self.glassThickness),
                           height: max(0, body.height - Self.glassThickness))
        let r = max(0, cornerRadius - Self.glassThickness)
        let diagonal = r * (1 - cos(.pi / 4))
        let topLeft = CGPoint(x: inner.minX, y: inner.minY)
        let leftCornerStart = CGPoint(x: inner.minX, y: inner.maxY - r)
        let leftCornerMid = CGPoint(x: inner.minX + diagonal, y: inner.maxY - diagonal)
        let leftFloor = CGPoint(x: inner.minX + r, y: inner.maxY)
        let rightFloor = CGPoint(x: inner.maxX - r, y: inner.maxY)
        let rightCornerMid = CGPoint(x: inner.maxX - diagonal, y: inner.maxY - diagonal)
        let rightCornerEnd = CGPoint(x: inner.maxX, y: inner.maxY - r)
        let topRight = CGPoint(x: inner.maxX, y: inner.minY)
        return [
            ("left-wall", topLeft, leftCornerStart),
            ("bottom-left-1", leftCornerStart, leftCornerMid),
            ("bottom-left-2", leftCornerMid, leftFloor),
            ("floor", leftFloor, rightFloor),
            ("bottom-right-1", rightFloor, rightCornerMid),
            ("bottom-right-2", rightCornerMid, rightCornerEnd),
            ("right-wall", rightCornerEnd, topRight),
        ]
    }

    /// Where a dropped ball starts: above the mouth, inside the neck's width, never touching a wall. Consecutive indexes use
    /// different lanes (centre first) and then stack upwards, so balls added together don't overlap.
    func spawnPoint(index: Int, ballDiameter: CGFloat) -> CGPoint {
        let radius = ballDiameter / 2
        let pitch = ballDiameter + 2
        let usable = max(0, neck.width - ballDiameter - 4)
        let laneCount = max(1, Int(usable / pitch) + 1)
        let lanes = Self.centreOutLanes(count: laneCount)
        let lane = lanes[index % laneCount]
        let level = index / laneCount
        let x = body.midX + (CGFloat(lane) - CGFloat(laneCount - 1) / 2) * pitch
        let y = mouth.minY - radius - 2 - CGFloat(level) * pitch
        return CGPoint(x: x, y: y)
    }

    /// A resting place for ball `index`, in rows from the floor up. Each row holds as many balls as
    /// fit between the collision segments at that height, so slots never cut a wall or corner.
    /// Used for the initial set and for the Reduce Motion path. Past the jar's capacity the rows
    /// continue above the mouth.
    func restingSlot(index: Int, ballDiameter: CGFloat) -> CGPoint {
        let radius = ballDiameter / 2
        var remaining = index
        var row = 0
        while true {
            let y = body.maxY - Self.glassThickness - radius - 2 - CGFloat(row) * (ballDiameter + 1)
            let (minX, maxX) = freeRange(atY: y, radius: radius)
            let count = maxX >= minX ? Int((maxX - minX) / ballDiameter) + 1 : 1
            if remaining < count {
                let rowWidth = CGFloat(count - 1) * ballDiameter
                let x = body.midX - rowWidth / 2 + CGFloat(remaining) * ballDiameter
                return CGPoint(x: x, y: y)
            }
            remaining -= count
            row += 1
        }
    }

    /// Moves a ball centre the shortest way out of any wall segment it overlaps. The physics solver
    /// lets a ball under a pile sink a few points into the floor; the jar applies this when it
    /// freezes a settled pile, so a frozen ball never cuts the glass.
    func pushedClear(of center: CGPoint, radius: CGFloat) -> CGPoint {
        var point = center
        for segment in collisionSegments {
            let closest = Self.closestPoint(on: segment.from, segment.to, to: point)
            let dx = point.x - closest.x, dy = point.y - closest.y
            let distance = hypot(dx, dy)
            guard distance < radius, distance > 0 else { continue }
            let push = radius - distance
            point = CGPoint(x: point.x + dx / distance * push, y: point.y + dy / distance * push)
        }
        return point
    }

    // MARK: - Private

    /// The horizontal range a ball centre at height `y` may take without touching any segment.
    private func freeRange(atY y: CGFloat, radius: CGFloat) -> (CGFloat, CGFloat) {
        let clearance = radius + 0.5
        let segments = collisionSegments
        func isClear(_ x: CGFloat) -> Bool {
            let point = CGPoint(x: x, y: y)
            return segments.allSatisfy { Self.distance(from: point, toSegment: $0.from, $0.to) >= clearance }
        }
        var minX = body.minX + clearance
        while minX < body.midX, !isClear(minX) { minX += 0.5 }
        // The jar is symmetric around its middle.
        return (minX, body.midX + (body.midX - minX))
    }

    private static func distance(from point: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let closest = closestPoint(on: a, b, to: point)
        return hypot(point.x - closest.x, point.y - closest.y)
    }

    private static func closestPoint(on a: CGPoint, _ b: CGPoint, to point: CGPoint) -> CGPoint {
        let dx = b.x - a.x, dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else { return a }
        let t = max(0, min(1, ((point.x - a.x) * dx + (point.y - a.y) * dy) / lengthSquared))
        return CGPoint(x: a.x + t * dx, y: a.y + t * dy)
    }

    /// Lane order that starts in the middle and alternates outwards: 5 lanes → 2, 1, 3, 0, 4.
    private static func centreOutLanes(count: Int) -> [Int] {
        let centre = (count - 1) / 2
        var lanes = [centre]
        var step = 1
        while lanes.count < count {
            if centre - step >= 0 { lanes.append(centre - step) }
            if centre + step < count, lanes.count < count { lanes.append(centre + step) }
            step += 1
        }
        return lanes
    }
}
