import Foundation

/// The row swap's All screens hop (#3756): past a row's last
/// window the window moves over to the next screen and nothing
/// comes back. Rows are Scrolling's and Monocle's order and a
/// Track's own track; a geometric layout trades (#3755). Also
/// home to the screen walk this and focus's hop share.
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

    /// The screens a hop from `origin` that way reaches, in
    /// `hopOrder`, each with the other Space it shows: the one walk
    /// focus's hop and a row swap's move-over (#3756) share.
    func hopAreas(
        from origin: SpaceID,
        in direction: Direction,
        band: CGRect
    ) -> [(area: PlacementID, space: SpaceID)] {
        guard let here = state.workspaces.placement(of: origin)
        else { return [] }
        return ScreenHop.hopOrder(
            from: here,
            in: direction,
            band: band,
            among: placementFrames()
        )
        .compactMap { area in
            state.workspaces.activeSpace(on: area)
                .flatMap { $0 == origin ? nil : (area, $0) }
        }
    }

    /// Moves a row's window into the Space the next screen in
    /// `hopOrder` shows — an empty one too, which focus's hop
    /// skips — at the end nearest the press, through the screen
    /// moves' one door. Focus follows unless the swap named its
    /// window (#2509). Nil leaves #3755's trade: no other screen,
    /// or a sticky window, as ruled.
    func moveOverScreens(_ edge: FocusEdge) -> CommandResponse? {
        guard edge.swapping, edge.alongRow,
            state.windows[edge.focused]?.isSticky != true,
            let (area, target) = hopAreas(
                from: edge.space.id,
                in: edge.direction,
                band: edge.frame
            ).first
        else { return nil }
        let response = moveToScreen(
            area,
            window: edge.focused,
            follow: edge.origin == nil,
            at: state.workspaces[target].flatMap {
                orderSide(of: $0, entering: edge.direction)
            }
        )
        // The move reorders both rows, as the trade it stands in
        // for does, so it arms that trade's restores (#150, #193).
        let active = state.workspaces.activeSpace
        if response.isSuccess,
            active == edge.space.id || active == target
        {
            scheduleScrollingZOrderRestoreIfOverflowing()
            scheduleTrackZOrderRestoreIfOverflowing()
        }
        return response
    }
}
