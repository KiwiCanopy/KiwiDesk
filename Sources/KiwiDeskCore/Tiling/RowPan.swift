import AppKit

/// A Scrolling row the fingers hold (#4515), from the first travel
/// past the slop to the lift. While it lives, its offset is where the
/// layout draws the row; `Space.scrollRest` keeps the last rest.
@MainActor
final class RowPan {
    let space: SpaceID
    var row: ScrollPan
    /// The focus the pan began on, a float's included: what an
    /// interruption, or a lift where it started, leaves in place.
    let startFocus: WindowID?
    /// The windows an edge raise brought to the front, in order.
    var raised: [WindowID] = []

    init(space: SpaceID, row: ScrollPan, startFocus: WindowID?) {
        self.space = space
        self.row = row
        self.startFocus = startFocus
    }

    /// Whether the layout still draws the row where this pan has it.
    /// It compares what the layout answers, so a new input of its
    /// needs no line here, save the two that decide only where the
    /// row may go from there.
    func matches(_ tiled: [WindowID], in context: LayoutContext) -> Bool {
        tiled == row.windows
            && context.scrolling.anchor == row.context.scrolling.anchor
            && context.screenNeighbors == row.context.screenNeighbors
            && ScrollingLayout().calculateGeometry(
                for: tiled,
                in: context
            ) == row.frames(at: row.offset)
    }
}

extension TilingEngine {
    func heldScrollOffset(of space: SpaceID) -> CGFloat? {
        rowPan.flatMap { $0.space == space ? $0.row.offset : nil }
    }

    /// Hands the row's windows to the fingers, with the bookkeeping
    /// `applyFrame` does for a slide; false where no display paces it.
    /// `reported` is each window's last frame in state.
    func beginRowPan(
        _ pan: RowPan,
        reported: [WindowID: CGRect],
        on screen: NSScreen
    ) -> Bool {
        var frames: [WindowID: CGRect] = [:]
        for id in pan.row.moving {
            frames[id] =
                animation.drawnFrame(window: id)
                ?? commandedFrame(of: id) ?? reported[id]
        }
        guard animation.hold(frames, on: screen) else { return false }
        for (id, frame) in frames {
            applier.sizeLedRuns[id] = nil
            applier.clearInstantTarget(id)
            noteWrite(id, frame)
        }
        rowPan = pan
        return true
    }

    /// Ends the pan and lets every held window go, at `speeds` where
    /// it has one: the one way out, so a hold never outlives its pan.
    func endRowPan(speeds: [WindowID: CGVector] = [:]) {
        rowPan = nil
        animation.letGo(speeds)
    }

    /// Moves the held windows to where the row is now, on whole
    /// points, so the gaps between them stay even.
    func moveRowPan(_ pan: RowPan) {
        animation.moveHeld(
            pan.row.frames(at: pan.row.offset.rounded())
                .mapValues(\.origin)
        )
    }
}
