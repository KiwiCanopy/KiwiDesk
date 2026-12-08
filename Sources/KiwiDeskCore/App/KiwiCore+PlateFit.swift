import Foundation

/// A plated BSP cell fitted across one split where the tiled
/// arrangement changes anyway (#3822): a window opened, closed,
/// hidden, minimized or back from either, moved between Spaces, or
/// floated, tiled or pocketed. Never at a reveal, a re-track, a
/// swap, a profile apply or a resize. The ruling is
/// `docs/design-decisions.md` ▸ *An app's minimum plates a cell,
/// never moves a cut*.
extension KiwiCore {
    /// Fits each of `spaces` whose windows are placed as BSP and
    /// answers the Spaces a split moved in. Ahead of the caller's
    /// own retile, which draws the fit.
    @discardableResult
    func fitPlates(in spaces: Set<SpaceID>) -> Set<SpaceID> {
        var fitted: Set<SpaceID> = []
        for id in spaces {
            guard let space = state.workspaces[id],
                state.placementMode(of: space) == .bsp,
                let screen = TilingEngine.screen(for: id, in: state)
            else { continue }
            let input = tiler.layoutInput(
                state: state,
                space: space,
                screen: screen
            )
            let writes = BspPlateFit.fits(
                windows: input.tiled,
                in: input.context,
                store: Self.storedBspRatio
            )
            for write in writes {
                writeBspSplit(
                    write.ratio,
                    owner: write.owner,
                    sideBySide: write.sideBySide,
                    for: id
                )
                onLog(
                    "plate fit: w\(write.borrower.raw) borrows from "
                        + "w\(write.lender.raw) on space \(id)"
                )
            }
            if !writes.isEmpty { fitted.insert(id) }
        }
        return fitted
    }

    /// Runs an act's `body`, then fits each of `spaces` whose tiled
    /// members it changed: a door's call, ahead of its own retile.
    /// A reorder changes no member, so a swap fits nothing.
    @discardableResult
    func fittingPlates<Result>(
        in spaces: Set<SpaceID>,
        _ body: () -> Result
    ) -> Result {
        let before = tiledMembers(of: spaces)
        let result = body()
        let after = tiledMembers(of: spaces)
        fitPlates(in: spaces.filter { before[$0] != after[$0] })
        return result
    }

    private func tiledMembers(
        of spaces: Set<SpaceID>
    ) -> [SpaceID: Set<WindowID>] {
        var out: [SpaceID: Set<WindowID>] = [:]
        for id in spaces {
            guard let space = state.workspaces[id] else { continue }
            out[id] = Set(state.effectiveTiledMembers(of: space))
        }
        return out
    }

    /// The Spaces a leaving window tiles in, read before the fold
    /// drops it: a destroyed or hidden window's, an exiting app's
    /// windows'. A float leaving reshapes nothing.
    func plateFitLeaving(of event: KiwiEvent) -> Set<SpaceID> {
        let leaving: [WindowID]
        switch event {
        case .windowDestroyed(let id, _), .windowHidden(let id):
            leaving = [id]
        case .appTerminated(let pid):
            leaving = state.windows.all.filter { $0.pid == pid }
                .map(\.id)
        default:
            return []
        }
        return Set(leaving.compactMap(tiledSpace(of:)))
    }

    /// Fits the Spaces an event's membership change reached: a new
    /// window's arrival or a return from a hide or minimize, a
    /// close, a minimize or a hide, an app's exit. A reveal and a
    /// re-track fit nothing, so an arrival whose create trails it
    /// waits for the next change.
    func fitPlates(
        after event: KiwiEvent,
        effects: AppliedEffects,
        provenance: ArrivalProvenance?,
        gone: WindowGoneReason?,
        leaving: Set<SpaceID>
    ) -> Set<SpaceID> {
        var spaces: Set<SpaceID> = []
        switch event {
        case .windowCreated(let window):
            let isNew = provenance == .created || provenance == .own
            if isNew || effects.appearedWasMinimized
                || effects.returnedFromHide,
                let space = tiledSpace(of: window.id)
            {
                spaces.insert(space)
            }
        case .windowDestroyed(_, let wasMinimized):
            if wasMinimized || gone == .closed { spaces = leaving }
        case .windowHidden, .appTerminated:
            spaces = leaving
        default:
            break
        }
        return spaces.isEmpty ? [] : fitPlates(in: spaces)
    }

    /// The Space `id` is a tiled member of, nil for a float.
    private func tiledSpace(of id: WindowID) -> SpaceID? {
        guard let home = state.workspaces.space(of: id),
            let space = state.workspaces[home],
            state.effectiveTiledMembers(of: space).contains(id)
        else { return nil }
        return home
    }
}
