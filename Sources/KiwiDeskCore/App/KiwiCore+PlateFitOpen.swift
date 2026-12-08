import Foundation

/// The open's late fit (#3822, ruling 1): a new window's minimum is
/// learned only by the asks after its open, so the fit its open owed
/// is paid once when that floor corroborates — inside the open's
/// settle (`FollowFocusIntent.drainWindow`) and only while nothing
/// else changed the Space's tiled order or session sizing since. Past
/// that the window plates until the next membership change, so no
/// cut moves under a settled layout.
extension KiwiCore {
    /// Owes `id`'s open a fit in `space`, against the tiled order and
    /// the session sizing as the open left them.
    func oweOpenFit(_ id: WindowID, in space: SpaceID) {
        guard let model = state.workspaces[space],
            state.placementMode(of: model) == .bsp
        else { return }
        plateFit.opens[id] = PlateFitLedger.Open(
            space: space,
            at: wallClock(),
            members: state.effectiveTiledMembers(of: model),
            ratios: sessionRatios(of: space),
            step: topUndoStep(of: space)
        )
    }

    private func topUndoStep(of space: SpaceID) -> UInt64? {
        guard
            case .ready(let step) =
                layoutHistory.history.candidate(.undo, of: space)
        else { return nil }
        return step.id
    }

    /// Pays each owed open whose window's floor has corroborated,
    /// ahead of the pass that draws it; drops one past its bound or
    /// whose Space changed. Asked at the head of every retile, so a
    /// confirmation's own placing pass pays it; never inside a user
    /// act's undo step, which would record the fit as the act's.
    func fitOpenedPlates() {
        guard !plateFit.opens.isEmpty, layoutHistory.pending == nil
        else { return }
        let now = wallClock()
        for (id, open) in plateFit.opens {
            let elapsed = now.timeIntervalSince(open.at)
            guard elapsed <= FollowFocusIntent.drainWindow,
                let model = state.workspaces[open.space],
                state.effectiveTiledMembers(of: model) == open.members,
                sessionRatios(of: open.space) == open.ratios,
                topUndoStep(of: open.space) == open.step
            else {
                plateFit.opens[id] = nil
                continue
            }
            guard let bound = tiler.sizeBound(for: id),
                bound.minWidth != nil || bound.minHeight != nil
            else { continue }
            plateFit.opens[id] = nil
            guard !fitPlates(in: [open.space], borrower: id).isEmpty
            else { continue }
            // Part of the open its step already rebased (#3601).
            carryPlateFits(
                [open.space],
                into: &layoutHistory.history,
                where: plateFit.satAtFit.contains
            )
            onLog(
                "plate fit: w\(id.raw) borrows at its open's settle, "
                    + "\(Int(elapsed * 1000)) ms after the open"
            )
        }
    }
}
