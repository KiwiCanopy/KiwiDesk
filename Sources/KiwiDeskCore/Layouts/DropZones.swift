import CoreGraphics

/// What a window dropped on a window of a Scrolling row does
/// (#4619). Named along and across the row, so a vertical row
/// needs no second set.
public enum DropPlace: Sendable, Equatable, CaseIterable {
    case swap
    /// Into the target's column, before or after the target in it.
    case joinBefore, joinAfter
    /// A column of its own, before or after the target's.
    case ownBefore, ownAfter
}

/// How much of a Scrolling window each `DropPlace` takes, and the
/// move that earns a join (#4619). The one home of these numbers
/// and of that rule: the preview, the drop and the Space overview
/// ask `place`, never a fraction of their own.
public struct DropZones: Sendable, Equatable {
    /// The share of the target along the row, at each end, that
    /// gives an own column.
    public var own: CGFloat
    /// The share of the target across the row, at each end, that
    /// joins its column.
    public var join: CGFloat
    /// How far the pointer must have moved across the row towards
    /// that end, as a share of the target: a sideways drag at any
    /// height stays a swap. Measured from the furthest point since
    /// the grab, since a title bar starts at the top and could
    /// never move up to it.
    public var clearMove: CGFloat

    public init(
        own: CGFloat = 0.2,
        join: CGFloat = 0.2,
        clearMove: CGFloat = 0.2
    ) {
        self.own = own
        self.join = join
        self.clearMove = clearMove
    }

    /// The place under `point`, which lies in `target`. `travelled`
    /// bounds every point the pointer has been at since the grab;
    /// `sharesColumn` says whether the dragged window leaves others
    /// behind in its column, without which an own column is the
    /// swap. In a corner the nearer end wins, each measured in its
    /// own zone.
    public func place(
        at point: CGPoint,
        in target: CGRect,
        rowIsHorizontal: Bool,
        travelled: CGRect,
        sharesColumn: Bool
    ) -> DropPlace {
        guard target.width > 0, target.height > 0 else { return .swap }
        let x = (point.x - target.minX) / target.width
        let y = (point.y - target.minY) / target.height
        let along = rowIsHorizontal ? x : y
        let across = rowIsHorizontal ? y : x
        let back =
            rowIsHorizontal
            ? (travelled.maxY - point.y) / target.height
            : (travelled.maxX - point.x) / target.width
        let forth =
            rowIsHorizontal
            ? (point.y - travelled.minY) / target.height
            : (point.x - travelled.minX) / target.width
        var near: [(depth: CGFloat, place: DropPlace)] = []
        if across < join, back >= clearMove {
            near.append((across / join, .joinBefore))
        }
        if 1 - across < join, forth >= clearMove {
            near.append(((1 - across) / join, .joinAfter))
        }
        if sharesColumn, along < own {
            near.append((along / own, .ownBefore))
        }
        if sharesColumn, 1 - along < own {
            near.append(((1 - along) / own, .ownAfter))
        }
        return near.min { $0.depth < $1.depth }?.place ?? .swap
    }
}
