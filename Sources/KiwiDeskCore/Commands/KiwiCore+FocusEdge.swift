import CoreGraphics
import Foundation

/// What a focus or swap key met at its last window that way
/// (#2493, #3755): the press, the setting it acts under and where
/// it stood.
struct FocusEdge {
    let args: [JSONValue]
    /// A swap trades with the window a focus would land on.
    let swapping: Bool
    let direction: Direction
    /// The press runs along a row's axis (`rowStep`): under All
    /// screens a row's swap moves over rather than trades (#3756).
    let alongRow: Bool
    let mode: FocusWrap
    let space: Space
    let focused: WindowID
    /// The focused window's slot, or its frame for a float.
    let frame: CGRect
    /// The tiled windows the search looked at, in their slots.
    let candidates: [(WindowID, CGRect)]
    /// What the lens leaves out, as `navigate` asked it (#2103).
    let skip: (WindowID) -> Bool
    /// The pointer's say on a wrap within the screen; a hop always
    /// hands it over (#2548), and no caller passing false reaches
    /// one, the scroll gesture reading All screens as This screen.
    let warp: Bool
    let origin: WindowID?
}

extension KiwiCore {
    /// Focus past the last window that way (#2493). Off answers
    /// nothing, leaving the caller's dead end; This screen wraps to
    /// the window nearest the opposite edge; All screens hops to
    /// the nearest screen that way showing a window, wrapping round
    /// its band, and wraps this screen where no other one has one.
    /// A swap trades with the window focus would land on (#3755).
    /// A layout's own steps reach this only past the end of their
    /// order, a run's hidden windows included (#2235).
    func focusPastEdge(_ edge: FocusEdge) -> CommandResponse? {
        // A swap from a window with no slot — a float — stops, as
        // the window-id swap refuses it (#3755).
        if edge.swapping, slotBlock(edge.focused) != nil { return nil }
        switch edge.mode {
        case .off:
            return nil
        case .thisScreen:
            return wrapThisScreen(edge)
        case .allScreens:
            if let hop = hopScreens(edge) {
                return hop
            }
            return navigate(
                edge.args,
                swapping: edge.swapping,
                warp: edge.warp,
                origin: edge.origin,
                wrap: .thisScreen
            )
        }
    }

    /// The geometric wrap: the window nearest the edge opposite
    /// the press, in the focused window's band, seeded through
    /// `Navigation.neighbor` — BSP, Stack and Grid alone, the
    /// array-order layouts wrapping in their own steps. A swap
    /// trades with it, refused onto a traveler (#435).
    private func wrapThisScreen(_ edge: FocusEdge) -> CommandResponse? {
        guard [.bsp, .stack, .grid].contains(edge.space.mode) else {
            return nil
        }
        let others = edge.candidates.filter { $0.0 != edge.focused }
        let bounds =
            screenFrame(of: edge.space.id)
            ?? others.reduce(edge.frame) { $0.union($1.1) }
        let seed = ScreenHop.entrySeed(
            into: bounds,
            entering: edge.direction,
            band: edge.frame
        )
        guard
            let target = Navigation.neighbor(
                from: seed,
                in: edge.direction,
                candidates: others,
                tie: navigationTie(
                    from: edge.focused,
                    tiled: state.effectiveTiledMembers(of: edge.space),
                    in: edge.space,
                    swapping: edge.swapping
                )
            )
        else { return nil }
        let landing = runWrapLanding(
            target,
            from: edge.focused,
            in: edge.space,
            direction: edge.direction,
            skip: edge.skip
        )
        if edge.swapping {
            if !refuseSwapOntoTraveler(landing, in: edge.space) {
                commitSwap(edge.focused, landing, in: edge.space)
            }
        } else {
            focusWindow(landing, warp: edge.warp)
        }
        return .ok()
    }

    /// A focus key on an empty Space, which has no window to step
    /// from: the hop `emptySpaceHop` names, else nil.
    func hopFromEmptySpace(
        _ space: Space,
        in direction: Direction,
        wrap: FocusWrap?
    ) -> CommandResponse? {
        guard let hop = emptySpaceHop(space, in: direction, wrap: wrap)
        else { return nil }
        followSwitch(to: hop.space, focusing: hop.window)
        return .ok()
    }

    /// Where a focus key on an empty Space lands: under All screens,
    /// a hop with its whole screen as the band; nil otherwise or
    /// with nowhere to land. The one answer the #292 preflight and
    /// `navigate` both read.
    func emptySpaceHop(
        _ space: Space,
        in direction: Direction,
        wrap: FocusWrap?
    ) -> (space: SpaceID, window: WindowID)? {
        guard (wrap ?? focusWrap.mode) == .allScreens,
            let band = screenFrame(of: space.id)
        else { return nil }
        return hopTarget(
            from: space.id,
            in: direction,
            band: band,
            leaving: nil
        )
    }

    /// The hop, switched to through the one `followSwitch`, which
    /// raises, focuses and hands the pointer over (#2548). A swap
    /// trades across the screens instead (#3755), focus following
    /// the window unless the swap named it (#2509); a row's swap
    /// moves over, nothing coming back (#3756).
    private func hopScreens(_ edge: FocusEdge) -> CommandResponse? {
        if let moved = moveOverScreens(edge) { return moved }
        guard
            let hop = hopTarget(
                from: edge.space.id,
                in: edge.direction,
                band: edge.frame,
                leaving: edge.focused,
                swapping: edge.swapping
            )
        else { return nil }
        if edge.swapping {
            return swapWindows(
                edge.focused,
                hop.window,
                focus: edge.origin == nil ? .follows : .untouched
            )
        }
        followSwitch(to: hop.space, focusing: hop.window)
        return .ok()
    }

    /// The first screen in `hopOrder` whose shown Space has a window
    /// to land on, and that window; `leaving` is the window the
    /// press left, nil from an empty Space. A swap's never lands
    /// on a float and breaks a tie by order, not focus history.
    private func hopTarget(
        from origin: SpaceID,
        in direction: Direction,
        band: CGRect,
        leaving: WindowID?,
        swapping: Bool = false
    ) -> (space: SpaceID, window: WindowID)? {
        let screens = placementFrames()
        let areas = hopAreas(from: origin, in: direction, band: band)
        for (area, shown) in areas {
            guard
                let space = state.workspaces[shown],
                let bounds = screens.first(where: { $0.id == area })?
                    .frame,
                let landing = landing(
                    in: space,
                    entering: direction,
                    band: band,
                    bounds: bounds,
                    leaving: leaving,
                    swapping: swapping
                )
            else { continue }
            return (shown, landing)
        }
        return nil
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

    /// Where a hop lands on `space`: an array layout's end of order
    /// on the entering side, else the window nearest the entering
    /// edge at the band's cross position — the whole screen's where
    /// the band meets none. A lens's skipped windows and a run's
    /// hidden ones are never landed on; a Space with no tiled
    /// window offers its floats, save to a swap. A tie returns to
    /// the window that held focus before `leaving` (#2619); a
    /// swap's takes the first in order.
    func landing(
        in space: Space,
        entering direction: Direction,
        band: CGRect,
        bounds: CGRect,
        leaving: WindowID?,
        swapping: Bool = false
    ) -> WindowID? {
        let skip = lensKeySkip() ?? { _ in false }
        let hidden = runHidden
        let tiled = state.effectiveTiledMembers(of: space)
            .filter { !skip($0) && !hidden.contains($0) }
        if let end = orderEnd(of: space, tiled, entering: direction) {
            return end
        }
        // The slot, else the last known frame — `navigate`'s rule.
        let slots = shownSlots()
        var candidates = tiled.compactMap { id in
            (slots[id] ?? state.windows[id]?.frame).map { (id, $0) }
        }
        // Floats keep the plain score, as the float tier does.
        var tie = navigationTie(
            from: leaving,
            tiled: swapping ? tiled : [],
            in: space,
            swapping: swapping
        )
        if candidates.isEmpty {
            guard !swapping else { return nil }
            tie = .none
            candidates = state.floatingFocusCandidates(of: space)
                .filter { !skip($0) }
                .compactMap { id in
                    state.windows[id].map { (id, $0.frame) }
                }
                .filter { !$0.1.isEmpty }
        }
        for seedBand in [band, bounds] {
            let seed = ScreenHop.entrySeed(
                into: bounds,
                entering: direction,
                band: seedBand
            )
            if let found = Navigation.neighbor(
                from: seed,
                in: direction,
                candidates: candidates,
                tie: tie
            ) {
                return found
            }
        }
        return nil
    }

    /// Scrolling's and Monocle's end of order on the side a step
    /// along their axis enters from (`orderSide`); nil across it
    /// and for every other layout.
    private func orderEnd(
        of space: Space,
        _ tiled: [WindowID],
        entering direction: Direction
    ) -> WindowID? {
        switch orderSide(of: space, entering: direction) {
        case .first?: tiled.first
        case .last?: tiled.last
        default: nil
        }
    }

    /// The AX visible frame of the screen `space` lays out on.
    func screenFrame(of space: SpaceID) -> CGRect? {
        state.workspaces.display(of: space).flatMap(handoffScreenFrame)
    }
}
