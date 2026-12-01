import Foundation

/// The Scrolling row's array-order step (#147), split out of
/// `KiwiCore+NavigateCommand` for file size.
extension KiwiCore {
    /// Steps or reorders along the scrolling axis in array
    /// order (#147).
    ///
    /// `focus`/`swap` in the resolved orientation's directions
    /// move to the previous/next tiled index — the row is the
    /// flat array, so array order IS spatial order, and slots
    /// pinned at a shared edge sliver (#142) cannot mislead a
    /// geometric search. Past an end both wrap to the far end
    /// when `wraps` (#168, This screen, #2493, #3755), a swap
    /// pushing the window there and the rest closing up; else
    /// nil (→ geometric navigation) for cross-axis directions,
    /// for a floating focused window, and for a non-wrapping
    /// step past the row's ends — at an end no tiled window
    /// lies further along the axis (slot positions are
    /// monotonic in array index), so the tiled search fails and
    /// only the float tier (#488) can answer; pinned twins are
    /// all tiled, so the fall-through can never land on one.
    func scrollingStep(
        _ direction: Direction,
        space: Space,
        focused: WindowID,
        swapping: Bool,
        warp: Bool,
        wraps: Bool,
        skip: (WindowID) -> Bool
    ) -> CommandResponse? {
        let horizontal =
            tiler.settings.resolvedScrolling(for: space.id)
            .orientation == .horizontal
        let step: Int
        switch direction {
        case .left where horizontal: step = -1
        case .right where horizontal: step = 1
        case .up where !horizontal: step = -1
        case .down where !horizontal: step = 1
        default: return nil
        }
        let tiled = state.effectiveTiledMembers(of: space)
        guard let index = tiled.firstIndex(of: focused)
        else { return nil }
        // Wrap past an end (#168). It keeps
        // array-index order, so the deferred-raise classifier
        // (#143/#158) reads it right without a special case:
        // wrapping forward to index 0 is a lower-index move —
        // a backward pan, raise deferred; wrapping backward to
        // the last index is a higher-index move — a forward
        // pan, raise immediate. Each matches a plain step in
        // that direction. `count > 1` skips a pointless
        // wrap-to-self on a single-window row.
        let wrap = wraps && tiled.count > 1
        guard
            let targetIndex = Navigation.arrayStep(
                from: index,
                step: step,
                count: tiled.count,
                wrap: wrap,
                skip: { skip(tiled[$0]) }
            )
        else { return nil }
        let target = tiled[targetIndex]
        if swapping {
            if refuseSwapOntoTraveler(target, in: space) {
                return .ok()
            }
            if Self.isWrap(from: index, to: targetIndex, step: step) {
                pushWrap(focused, to: target, in: tiled, space: space)
            } else {
                state.workspaces.withSpace(space.id) {
                    $0.swap(focused, target)
                }
                finishRowReorder(in: space)
            }
        } else {
            // A scroll gesture passes false: a pointer moved
            // mid-gesture would carry it off its own screen.
            focusWindow(target, warp: warp)
        }
        return .ok()
    }
}
