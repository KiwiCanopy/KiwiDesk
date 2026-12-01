import AppKit
import Foundation

/// Directional `focus` / `swap` navigation, split out of
/// `KiwiCore+Commands` for file size.
extension KiwiCore {
    /// `warp: false` is a scroll gesture's (#1656): the pointer
    /// stays where the hand holds it. Every step, a gesture's too,
    /// skips what a lens leaves out (`lensKeySkip`, #2103 rulings
    /// 35, 44, 45). `origin` steps from a named member of the
    /// active Space instead of the focus anchor (#2509). `wrap`
    /// stands in for the focus-wrap setting (#2493): the scroll
    /// gesture's never crosses screens, and the screen hop's
    /// last resort wraps this screen.
    func navigate(
        _ args: [JSONValue],
        swapping: Bool,
        warp: Bool = true,
        origin: WindowID? = nil,
        wrap: FocusWrap? = nil
    ) -> CommandResponse {
        guard let raw = args.first?.stringValue,
            let direction = Direction(rawValue: raw)
        else {
            return .expected(Direction.self)
        }
        guard let space = activeSpace else {
            return .fail("no focused window")
        }
        // The origin is the focus ANCHOR, never `space.focused`:
        // a tiled-sticky traveler can hold the system focus yet
        // never be the membership-guarded `focused` slot (#431),
        // so `space.focused` would navigate from the previously
        // focused LOCAL window — trapping the user on the
        // traveler (every press recomputes from the stale
        // origin, so it re-targets the traveler or dead-ends)
        // and flashing the dead-end cue on the wrong ring.
        let tiled = state.effectiveTiledMembers(of: space)
        guard
            let focused = origin
                ?? state.focusAnchor(of: space, tiled: tiled)
        else {
            // An empty Space still crosses screens (#2493).
            if !swapping,
                let hop = hopFromEmptySpace(
                    space,
                    in: direction,
                    wrap: wrap
                )
            {
                return hop
            }
            return .fail("no focused window")
        }
        // Swapping FROM a traveler is refused up front, for every
        // layout path below: a traveler is a member only of its
        // home space, so `Space.swap` on the active space would
        // silently no-op (#414 v2) — explain with the home-space
        // pill on the traveler instead of a dead swap (#435).
        if swapping, refuseSwapOntoTraveler(focused, in: space) {
            return .ok()
        }
        let skip = lensKeySkip() ?? { _ in false }
        let wrapMode = wrap ?? focusWrap.mode
        let wraps = wrapMode == .thisScreen
        // Monocle windows all share one frame, so geometric
        // neighbor search finds nothing. Directions on the
        // configured orientation axis cycle the window order
        // instead; the cross axis falls through.
        if space.mode == .monocle,
            let response = monocleCycle(
                direction,
                space: space,
                focused: focused,
                swapping: swapping,
                warp: warp,
                wraps: wraps,
                skip: skip
            )
        {
            return response
        }
        // Scrolling pins overflowing slots at identical edge
        // frames (#142), so geometric search ties among them
        // and picks the wrong window (#147). Directions on the
        // scroll axis step the flat array instead; the cross
        // axis falls through, like monocle.
        if space.mode == .scrolling,
            let response = scrollingStep(
                direction,
                space: space,
                focused: focused,
                swapping: swapping,
                warp: warp,
                wraps: wraps,
                skip: skip
            )
        {
            return response
        }
        // Track spaces step in array order too (#128): within
        // the track along the axis, and across tracks to the next
        // track's window nearest by centre (#2619). Nil falls
        // through like above.
        if space.mode == .track,
            let response = trackStep(
                direction,
                space: space,
                focused: focused,
                swapping: swapping,
                warp: warp,
                wraps: wraps,
                skip: skip
            )
        {
            return response
        }
        // A run that hides windows steps through them in drawn
        // order, whatever layout drew it (#2235, #2541) — Track's
        // own step above already walked its tracks; a Space with
        // no run falls through.
        if space.mode != .track,
            let response = runStep(
                direction,
                space: space,
                focused: focused,
                swapping: swapping,
                warp: warp,
                skip: skip
            )
        {
            return response
        }
        // Navigate the layout's slots, not live AX frames:
        // live frames are stale mid-animation or when an app
        // misses a move notification, and cascaded windows
        // overlap anyway. Floating windows (no slot) fall
        // back to their last known frame.
        // A window a run hides shares its edge slot's frame: the
        // search sees only the shown slots (#2235).
        let slots = shownSlots()
        guard
            let frame = slots[focused]
                ?? state.windows[focused]?.frame
        else {
            return .fail("no focused window")
        }
        let hidden = runHidden
        let candidates = tiled.filter {
            $0 != focused && !skip($0) && !hidden.contains($0)
        }
        .compactMap { id -> (WindowID, CGRect)? in
            guard
                let slot = slots[id]
                    ?? state.windows[id]?.frame
            else { return nil }
            return (id, slot)
        }
        // A swap from inside an overflow cascade must reach the
        // tiled neighbor outside the pile, not reorder the pile
        // (#172): drop the focused window's pile-mates from the
        // candidate set so the geometric search skips past them.
        // Not for `focus` — only `swap` — and only when enabled.
        var searchCandidates = candidates
        if swapping, tiler.settings.swapSkipsCascade {
            let pile = Navigation.pileMates(
                of: focused,
                among: candidates + [(focused, frame)]
            )
            if !pile.isEmpty {
                searchCandidates = candidates.filter {
                    !pile.contains($0.0)
                }
            }
        }
        // Monocle `park` (#881): the parked members leave the
        // tiled tier. Their corner slivers are real frames now,
        // so the cross-axis search — and the dead-end
        // fall-through of an unwrapped cycle — would
        // geometric-hit the pile: an accidental tile jump that
        // also made the focus wrap look inert, since focusing a
        // parked member SHOWS it (owner QA 2026-08-18). The
        // SHOWN member stays a candidate, so the #488
        // float→tile hop still lands; under `stack` nothing
        // changes (members share one frame, which the search
        // never finds).
        if space.mode == .monocle,
            tiler.settings.resolvedMonocle(for: space.id)
                .hideStyle == .park
        {
            let shown = MonocleLayout.shownMember(
                anchor: tiler.layoutInput(state: state)?
                    .context.focused,
                of: tiled
            )
            searchCandidates = searchCandidates.filter {
                $0.0 == shown
            }
        }
        // Two-tier candidate search (#488): tiled slots first;
        // when no tiled candidate lies in the direction, the
        // float tier (focus only, live frames) keeps a visible
        // floating window from being a directional dead end.
        guard
            let target = Navigation.neighbor(
                from: frame,
                in: direction,
                candidates: searchCandidates,
                tie: navigationTie(
                    from: focused,
                    tiled: tiled,
                    in: space,
                    swapping: swapping
                )
            )
                ?? floatTierTarget(
                    from: frame,
                    in: direction,
                    space: space,
                    focused: focused,
                    swapping: swapping,
                    skip: skip
                )
        else {
            // The last window that way: the focus-wrap setting
            // decides, for a swap too (#2493, #3755).
            if let response = focusPastEdge(
                FocusEdge(
                    args: args,
                    swapping: swapping,
                    direction: direction,
                    mode: wrapMode,
                    space: space,
                    focused: focused,
                    frame: frame,
                    candidates: searchCandidates,
                    skip: skip,
                    warp: warp,
                    origin: origin
                )
            ) {
                return response
            }
            // Dead end — no window that way. Rubber-band the ring
            // toward the wall (#436); wordless, unlike the traveler
            // pill (#435). Fires for focus and swap alike.
            flashDeadEnd(focused, direction: direction)
            return .fail("no window \(raw) of focus")
        }
        if swapping {
            // A keyboard swap onto a tiled-sticky traveler is a
            // semantic refusal, not a dead-end: explain it with the
            // pill (#435), never the rubber-band cue reserved for a
            // true no-candidate edge (#436).
            if refuseSwapOntoTraveler(target, in: space) {
                return .ok()
            }
            commitSwap(focused, target, in: space)
        } else {
            focusWindow(target, warp: warp)
        }
        return .ok()
    }

    /// Swaps two members of `space` in its row, retiles and arms
    /// the z-order restore the swap owes — the one tail of the
    /// directional swap and the window-id one (#2509). `stateChange` names a
    /// float trade's tiling window, which follows `on_state_change`
    /// rather than `on_window_swap` (#2887 ▸ Ruling 6).
    func commitSwap(
        _ a: WindowID,
        _ b: WindowID,
        in space: Space,
        stateChange: Set<WindowID> = []
    ) {
        let crossedZones = crossesStackBoundary(a, b, in: space)
        state.workspaces.withSpace(space.id) { $0.swap(a, b) }
        if stateChange.isEmpty {
            retile(animated: tiler.settings.animations.onWindowSwap)
        } else {
            retile(stateChange: stateChange)
        }
        // Every arm reads the active Space: a two-id swap in a
        // Space nobody is on scrambles nothing on screen (#2509).
        guard space.id == state.workspaces.activeSpace else { return }
        // A scrolling swap can push a window into an edge pile
        // whose stacking then goes stale (#150); a track swap
        // that fell through to the geometric search can
        // scramble a track's overflow pile (#193); a stack swap
        // that crosses the master boundary scrambles the
        // cascade. All three gates are mode-exclusive.
        if space.mode == .scrolling {
            scheduleScrollingZOrderRestoreIfOverflowing()
        } else if space.mode == .track {
            scheduleTrackZOrderRestoreIfOverflowing()
        } else if crossedZones {
            scheduleZOrderRestore()
        }
    }
}
