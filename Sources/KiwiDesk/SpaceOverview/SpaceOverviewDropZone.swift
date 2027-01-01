import CoreGraphics
import KiwiDeskCore

/// Which part of a window in the Space overview a drop acts on
/// (#4528).
extension DropFlow {
    /// What a drop on a window does.
    enum Drop: Sendable, Equatable {
        case beside(NeighborSide)
        case swap
    }

    /// Below `thirds` points an edge takes a third of the window,
    /// below `halves` the edges take all of it.
    static let thirds: CGFloat = 64
    static let halves: CGFloat = 36
    /// How far the pointer leaves `held`'s part before it changes.
    static let slack: CGFloat = 4

    /// The drop at `point` of a window drawn at `size`, both in
    /// points from its top left corner. `swaps` is false for several
    /// windows, which trade with none; `held` is the drop shown now.
    func drop(
        at point: CGPoint,
        in size: CGSize,
        swaps: Bool = true,
        holding held: Drop? = nil
    ) -> Drop {
        let length = horizontal ? size.width : size.height
        let along = horizontal ? point.x : point.y
        let position = reversed ? length - along : along
        var before = length / 2
        var after = length / 2
        if swaps, length >= Self.halves {
            let edge =
                length < Self.thirds
                ? length / 3 : min(max(length / 4, 16), 48)
            before = edge
            after = length - edge
        }
        switch held {
        case .beside(.before): before += Self.slack
        case .beside(.after): after -= Self.slack
        case .swap where before < after:
            before -= Self.slack
            after += Self.slack
        case .swap, nil: break
        }
        if held == .beside(.after), position >= after {
            return .beside(.after)
        }
        if position < before { return .beside(.before) }
        return position >= after ? .beside(.after) : .swap
    }
}
