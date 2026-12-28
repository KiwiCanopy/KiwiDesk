import Foundation

/// `toggle_pocket_window` (#2675): marks the focused window — or
/// the one an id names (#2612 ▸ 4) — the pocket window, or unmarks
/// it, tiling it. Marking floats it at the float size as a Float
/// does and leaves it out; `pocket` then pockets and takes out that
/// window alone, marking the focus first where none is marked.
extension KiwiCore {
    func togglePocketWindowCommand(_ args: [JSONValue]) -> CommandResponse {
        _ = emptyPocketIfGone()
        let id: WindowID
        switch commandTarget("toggle_pocket_window", args) {
        case .refused(let response): return response
        case .window(let target): id = target
        }
        guard let window = state.windows[id]
        else { return .fail("unknown window: \(id.raw)") }
        if let app = state.pocketKeyOwner(of: id) {
            return refuseKeyedPocketWindow(id, app: app)
        }
        if state.pocketPhase(of: id) != nil {
            unmarkPocketWindow(id)
            return .ok()
        }
        if let reason = pocketBlock(window) { return .fail(reason) }
        markAsPocketWindow(id)
        return .ok()
    }

    /// Makes `id` the pocket window, out where it is, at the float
    /// size there and then (#2672) — the one resize a pocket window
    /// takes, and none for a window already floating (owner, #2675);
    /// a take-out keeps its frame. Out, it is placed where it shows;
    /// the `pocket` fallback files the same frame through
    /// `becomePocketWindow` instead.
    /// `owner` ties it to its app's Pocket key (#2612); an arrival
    /// passes `retiling: false`, its event retile being the pass.
    func markAsPocketWindow(
        _ id: WindowID,
        owner: String? = nil,
        retiling: Bool = true
    ) {
        let wasFloating = isEffectiveFloatForPlacement(id)
        // The mark floats it, which reshapes its Space (#3822).
        let home = state.workspaces.space(of: id)
        let marked = fittingPlates(in: home.map { [$0] } ?? []) {
            state.markPocketWindow(
                id,
                owner: owner,
                arrangement: home.flatMap(sizingOwner(of:)),
                desktop: home.flatMap(sizesDesktop(of:))
            )
        }
        guard marked else { return }
        onLog("pocket: w\(id.raw) marked")
        if retiling { retile() }
        if !wasFloating { placeFloating(id) }
    }

    /// Empties `id`'s slot and tiles it on the active Space, as a
    /// Tile does (owner, #2680); a window a Tile refuses stays a
    /// float. Only an out window holds the focus the verb reads.
    ///
    /// Back in the Space, arrangement and Desktop it left, it takes
    /// its old place in the row and its sizes (#4236); anywhere else
    /// it joins the end.
    func unmarkPocketWindow(_ id: WindowID) {
        let place = state.takeRowPlace(of: id)
        state.releasePocketWindow(id)
        // Out, it drew on every Space; it stays on the one shown.
        let home = state.workspaces.space(of: id)
        if let active = state.workspaces.activeSpace, home != active {
            fileMembership(id, into: active, from: home)
        }
        if let place {
            // A Desktop nobody read rules nothing out, as `heldAway`
            // counts it.
            let desktop = sizesDesktop(of: place.space) ?? place.desktop
            if state.workspaces.space(of: id) == place.space,
                sizingOwner(of: place.space) == place.arrangement,
                desktop == place.desktop || place.desktop == nil
            {
                state.returnToRow(place, of: id)
            } else {
                state.giveUpColumn(of: place)
            }
            // No step holds the slot this empties.
            layoutHistory.raise(.clear)
            endEmptySizes(leaving: place)  // #4236
        }
        onLog("pocket: w\(id.raw) unmarked")
        guard tileRefusal(of: id)?.refusesTile != true else {
            return retile()
        }
        _ = setFloating(id, false)
    }
}
