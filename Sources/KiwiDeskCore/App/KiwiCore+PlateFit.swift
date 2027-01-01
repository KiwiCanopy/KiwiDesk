import Foundation

/// A plated BSP cell fitted across its own cuts where the tiled
/// arrangement changes anyway (#3822): a window opened, closed,
/// hidden, minimized or back from either, out of full screen, moved
/// between Spaces, or floated, tiled or pocketed. Never at a reveal,
/// a re-track, a swap, a profile apply, a resize, a subrole or an
/// overlay change. The ruling is
/// `docs/design-decisions.md` ▸ *An app's minimum plates a cell,
/// never moves a cut*.
extension KiwiCore {
    /// Fits each of `spaces` whose windows are placed as BSP and
    /// answers the Spaces a split moved in, filed for the event's
    /// rebase. Ahead of the caller's own retile, which draws the
    /// fit. `borrower` limits the writes to that window's.
    @discardableResult
    func fitPlates(
        in spaces: Set<SpaceID>,
        borrower: WindowID? = nil
    ) -> Set<SpaceID> {
        var fitted: Set<SpaceID> = []
        for id in spaces {
            let writes = plateFits(in: id, borrower: borrower)
            if !writes.isEmpty { noteHistoryAtFit(id) }
            writePlateFits(writes, in: id)
            for write in writes {
                onLog(
                    "plate fit: w\(write.borrower.raw) borrows from "
                        + "w\(write.lender.raw) on space \(id)"
                )
            }
            if !writes.isEmpty { fitted.insert(id) }
        }
        plateFit.eventFits.formUnion(fitted)
        return fitted
    }

    /// The writes that would fit `id` now; none where its windows are
    /// not placed as BSP.
    func plateFits(
        in id: SpaceID,
        borrower: WindowID? = nil
    ) -> [BspPlateFit.Write] {
        // A Space pinned to a gone screen would fit another's.
        let pinned = state.workspaces.display(of: id)
        guard let space = state.workspaces[id],
            state.placementMode(of: space) == .bsp,
            pinned.map({ TilingEngine.screen(for: $0) != nil }) ?? true,
            let screen = TilingEngine.screen(for: id, in: state)
        else { return [] }
        let input = tiler.layoutInput(
            state: state,
            space: space,
            screen: screen
        )
        return BspPlateFit.fits(
            windows: input.tiled,
            in: input.context,
            borrower: borrower,
            store: Self.storedBspRatio
        )
    }

    /// The session sizes alone; an act owes the rest (`fitPlates`).
    func writePlateFits(_ writes: [BspPlateFit.Write], in id: SpaceID) {
        for write in writes {
            writeBspSplit(
                write.ratio,
                owner: write.owner,
                sideBySide: write.sideBySide,
                for: id
            )
        }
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
    /// drops it: a destroyed or hidden window's. A float
    /// leaving reshapes nothing.
    func plateFitLeaving(of event: KiwiEvent) -> Set<SpaceID> {
        let leaving: [WindowID]
        switch event {
        case .windowDestroyed(let id, _), .windowHidden(let id),
            .windowFloatChanged(let id, _):
            leaving = [id]
        default:
            return []
        }
        return Set(leaving.compactMap(tiledSpace(of:)))
    }

    /// Fits the Spaces an event's membership change reached: a new
    /// window's arrival (a close's return among them), a return from
    /// a hide or minimize, a
    /// close, a minimize or a hide. A reveal and a
    /// re-track fit nothing, so an arrival whose create trails it
    /// waits for the next change. The caller asks only ahead of an
    /// event retile, which draws the fit.
    @discardableResult
    func fitPlates(
        after event: KiwiEvent,
        effects: AppliedEffects,
        provenance: ArrivalProvenance?,
        gone: WindowGoneReason?,
        leaving: Set<SpaceID>
    ) -> Set<SpaceID> {
        var spaces: Set<SpaceID> = []
        var opened: (WindowID, SpaceID)?
        switch event {
        case .windowCreated(let window):
            // A window shown again after a close is placed as new.
            let isNew =
                provenance == .created || provenance == .own
                || effects.closedReturnPlacedAsNew
            if isNew || effects.appearedWasMinimized
                || effects.returnedFromHide,
                let space = tiledSpace(of: window.id)
            {
                spaces.insert(space)
                if isNew { opened = (window.id, space) }
            }
        case .windowFullscreenChanged(let id, false):
            spaces = tiledSpace(of: id).map { [$0] } ?? []
        case .windowFloatChanged(let id, _):
            // Either way: a float flip leaves or joins the tiled set.
            spaces = leaving.union(tiledSpace(of: id).map { [$0] } ?? [])
        case .windowDestroyed(_, let wasMinimized):
            if wasMinimized || gone == .closed { spaces = leaving }
        case .windowHidden:
            spaces = leaving
        default:
            break
        }
        let fitted = spaces.isEmpty ? [] : fitPlates(in: spaces)
        // Taken after the open's own fit, which it must not void.
        if let (id, space) = opened { oweOpenFit(id, in: space) }
        return fitted
    }

    /// The Space `id` is a tiled member of, nil for a float.
    func tiledSpace(of id: WindowID) -> SpaceID? {
        guard let home = state.workspaces.space(of: id),
            let space = state.workspaces[home],
            state.effectiveTiledMembers(of: space).contains(id)
        else { return nil }
        return home
    }
}
