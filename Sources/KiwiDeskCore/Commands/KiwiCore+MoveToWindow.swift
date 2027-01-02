import Foundation

/// Why no window can be put beside `target` (#4528). What keeps the
/// moved window where it is, is a Space move's own refusal.
enum NeighborBlock: Equatable {
    case sameWindow
    /// Floating, or in a Space that lays nothing out.
    case floating(WindowID)
    /// Pocketed, filed nowhere or in native full screen.
    case noPlace(WindowID)
    /// Drawn in another Space than its own, whose order it stands in.
    case visiting(WindowID)
    /// Asked to share a column where the layout has none (#4619).
    case noColumns(SpaceID)
}

/// `move_to_window` and `move_to_window_and_follow` (#4528): the
/// window goes directly before or after another in its Space's order,
/// or into its column in a Scrolling one (#4619).
/// Within one Space that is a reorder, which ends as a swap does;
/// from another it is a Space move that names its slot.
extension KiwiCore {
    nonisolated static let moveToWindowCommand = "move_to_window"
    nonisolated static let moveToWindowFollowingCommand =
        "move_to_window_and_follow"

    func moveToWindow(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        let follow = command == Self.moveToWindowFollowingCommand
        guard let first = args.first, first.numberValue != nil else {
            return .fail("expected window id")
        }
        let target: WindowID
        switch windowTarget(first) {
        case .refused(let response): return response
        case .window(let id): target = id
        }
        guard args.count > 1,
            let place = args[1].stringValue.flatMap(NeighborPlace.init)
        else { return .expected(NeighborPlace.self) }
        switch commandTarget(command, args) {
        case .refused(let response): return response
        case .window(let window):
            return putBeside(window, place, target, follow: follow)
        }
    }

    private func putBeside(
        _ window: WindowID,
        _ spot: NeighborPlace,
        _ target: WindowID,
        follow: Bool
    ) -> CommandResponse {
        let side = spot.side
        if let refusal = spaceMoveRefusal(window) { return refusal }
        if let block = neighborBlock(window, target) {
            return refuseNeighbor(block)
        }
        guard let home = state.workspaces.space(of: target),
            let space = state.workspaces[home]
        else { return refuseNeighbor(.noPlace(target)) }
        if spot.joins {
            guard space.mode == .scrolling else {
                return refuseNeighbor(.noColumns(home))
            }
            guard sharesColumns(home) else {
                return refuseSharedColumns(window, in: space)
            }
        }
        let away = state.workspaces.space(of: window)
        guard away == home else {
            let response = moveToSpace(
                window,
                home,
                follow: follow,
                at: spot.joins
                    ? .sharing(target, side) : .beside(target, side)
            )
            // One put into the middle of a pile sits there unstacked,
            // as after a trade (#150, #193).
            let active = state.workspaces.activeSpace
            if response.isSuccess, active == home || active == away {
                scheduleScrollingZOrderRestoreIfOverflowing()
                scheduleTrackZOrderRestoreIfOverflowing()
            }
            return response
        }
        let masters = stackMasters(of: space)
        let tiles = tilesInOrder
        let fresh = ColumnID()
        var moved = false
        state.workspaces.withSpace(home) {
            moved =
                spot.joins
                ? $0.join(window, side, target, fresh: fresh)
                : $0.place(window, side, target, isTiled: tiles)
        }
        if moved {
            state.returnLentWidth(heldBy: window, in: space)  // #4236
            if side == .before {
                state.returnLentWidth(heldBy: target, in: space)
            }
            finishSwap(
                in: space,
                crossedZones: masters
                    != state.workspaces[home].flatMap(stackMasters(of:))
            )
        }
        guard follow else { return .ok() }
        if home == state.workspaces.activeSpace {
            focusWindow(window, warp: true)
        } else {
            followSwitch(to: home, focusing: window)
        }
        return .ok()
    }

    /// Pure: it cues nothing. The moved window is judged as it will
    /// be in the target's Space, so one from a Space without tiling
    /// passes.
    func neighborBlock(
        _ window: WindowID,
        _ target: WindowID
    ) -> NeighborBlock? {
        guard window != target else { return .sameWindow }
        guard let home = state.workspaces.space(of: target),
            state.windows[target]?.isFullscreen != true
        else { return .noPlace(target) }
        if isEffectiveFloatForPlacement(target) { return .floating(target) }
        if state.windows[window]?.isFloating == true {
            return .floating(window)
        }
        if floatPlacementSpace(of: target) != home {
            return .visiting(target)
        }
        if state.workspaces.space(of: window) == home,
            floatPlacementSpace(of: window) != home
        {
            return .visiting(window)
        }
        return nil
    }

    private func refuseNeighbor(_ block: NeighborBlock) -> CommandResponse {
        switch block {
        case .sameWindow:
            return .fail("cannot move a window next to itself")
        case .floating(let id):
            return .fail("floating window \(id.raw) has no place in the order")
        case .noPlace(let id):
            return .fail("window \(id.raw) has no place in a Space's order")
        case .visiting(let id):
            return .fail("sticky window \(id.raw) is not in its own Space")
        case .noColumns(let id):
            return .fail("space \(id) has no columns to join")
        }
    }

    /// A member that fills a slot: no float, and no native full-screen
    /// window (#670).
    var tilesInOrder: (WindowID) -> Bool {
        let windows = state.windows
        return { id in
            guard let window = windows[id] else { return false }
            return !window.isFloating && !window.isFullscreen
        }
    }
}
