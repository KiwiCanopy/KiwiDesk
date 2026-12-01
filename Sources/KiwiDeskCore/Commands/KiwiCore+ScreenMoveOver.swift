import Foundation

/// The row swap's All screens hop (#3756): past a row's last
/// window the window moves over to the next screen and nothing
/// comes back. Rows are Scrolling's and Monocle's order and a
/// Track's own track; a geometric layout trades (#3755).
extension KiwiCore {
    /// The step a press makes along a row's axis — +1 toward the
    /// end of its order, -1 toward the start — or nil across it
    /// and in a layout with no row. The one along/across answer
    /// `trackStep`, `orderSide` and `FocusEdge` read.
    func rowStep(_ direction: Direction, in space: Space) -> Int? {
        let horizontal: Bool
        switch space.mode {
        case .scrolling:
            horizontal =
                tiler.settings.resolvedScrolling(for: space.id)
                .axisIsHorizontal
        case .monocle:
            horizontal =
                tiler.settings.resolvedMonocle(for: space.id)
                .orientation == .horizontal
        case .track:
            horizontal =
                tiler.settings.resolvedTrack(for: space.id).axis
                != .vertical
        default:
            return nil
        }
        switch direction {
        case .right where horizontal, .down where !horizontal:
            return 1
        case .left where horizontal, .up where !horizontal:
            return -1
        default:
            return nil
        }
    }

    /// The end of Scrolling's or Monocle's order a press entering
    /// `space` that way meets first; nil across the axis and for
    /// every other layout, which places an arrival its own way.
    func orderSide(
        of space: Space,
        entering direction: Direction
    ) -> SpawnPlacement? {
        guard [.scrolling, .monocle].contains(space.mode),
            let step = rowStep(direction, in: space)
        else { return nil }
        return step > 0 ? .first : .last
    }

    /// Moves a row's window into the Space the next screen in
    /// `hopOrder` shows — an empty one too, which focus's hop
    /// skips — at the end nearest the press, through
    /// `moveToSpace` and its refusals. Focus follows unless the
    /// swap named its window (#2509). Nil leaves the trade:
    /// no other screen, or a sticky window the move would refuse.
    func moveOverScreens(_ edge: FocusEdge) -> CommandResponse? {
        guard edge.swapping, edge.alongRow,
            let here = state.workspaces.placement(of: edge.space.id)
        else { return nil }
        let order = ScreenHop.hopOrder(
            from: here,
            in: edge.direction,
            band: edge.frame,
            among: placementFrames()
        )
        guard
            let (area, target) = order.lazy.compactMap({ area in
                self.state.workspaces.activeSpace(on: area).map {
                    (area, $0)
                }
            }).first(where: { $0.1 != edge.space.id }),
            stickyMoveBlock(edge.focused, to: target) == nil
        else { return nil }
        if let refusal = spaceMoveRefusal(edge.focused) {
            return refusal
        }
        // A screen on a full-screen or system Space takes no
        // window, as `move_to_display` refuses it (#3117).
        guard screenShowsUserSpace(on: area.display) else {
            let refusal = WindowActionRefusal.screenShowsFullScreen
            cueWindowAction(refusal, on: edge.focused)
            return .fail(refusal.logReason)
        }
        return moveToSpace(
            edge.focused,
            target,
            follow: edge.origin == nil,
            at: state.workspaces[target].flatMap {
                orderSide(of: $0, entering: edge.direction)
            }
        )
    }
}
