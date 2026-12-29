import Foundation

/// Layout undo across a window opening or closing (#3601): the
/// event fold rebases the stored steps instead of leaving them to
/// clear at the next undo. A window that closed, was minimized
/// (#3878) or hidden (#3882) leaves every step; one placed by
/// `new_window_placement` joins every step of its Space the way it
/// was placed, a hide's return and an un-minimize in its own Space
/// (#4236) join each at their rank, and a native tab's rekey renames it in
/// every step (#3996). Any other membership change — a return
/// from another Desktop, a track spawn, a move between Spaces —
/// still clears lazily, as #3515 ruled.
extension KiwiCore {
    /// Every Space's arrangement ahead of a fold that can change
    /// membership, or nil where nothing could be rebased: no
    /// history, or an act open whose step reads the change itself.
    struct LayoutUndoFold {
        let event: KiwiEvent
        let before: [SpaceID: SpaceArrangement]
    }

    func layoutUndoFold(for event: KiwiEvent) -> LayoutUndoFold? {
        plateFit.eventFits = []  // every event starts clean
        plateFit.satAtFit = []
        switch event {
        case .windowCreated, .windowDestroyed, .windowHidden:
            break
        default: return nil
        }
        let ledger = layoutHistory
        guard ledger.depth == 0, ledger.pending == nil,
            !ledger.history.isEmpty
        else { return nil }
        return LayoutUndoFold(event: event, before: layoutArrangements())
    }

    /// Rebases the history over the windows the fold and its
    /// handler opened or closed. Anything else the handler wrote —
    /// a heal, a rider re-filed — leaves the stored after behind,
    /// so the next undo clears as before.
    func rebaseLayoutUndo(
        _ fold: LayoutUndoFold?,
        effects: AppliedEffects,
        gone: WindowGoneReason?
    ) {
        guard layoutHistory.pending == nil else { return }
        guard let fold else {
            // A full-screen exit or float flip fits in sizing alone.
            carryPlateFits(
                plateFit.eventFits,
                into: &layoutHistory.history,
                where: plateFit.satAtFit.contains
            )
            return
        }
        let after = layoutArrangements()
        let was = Self.members(fold.before)
        let now = Self.members(after)
        let closed = Set(was.keys).subtracting(now.keys)
        let opened = Set(now.keys).subtracting(was.keys)
        // A minimize or a hide leaves as a close does (#3878,
        // #3882), its BSP splits kept where the live store keeps
        // them.
        let reason = gone ?? fold.event.impliedGoneReason
        let leaves = reason?.leavesStoredSteps ?? false
        let keepsSplits = reason.map { !$0.endsWindowRecords } ?? false
        let rebase: (SpaceID, SpaceArrangement) -> SpaceArrangement
        if !closed.isEmpty, opened.isEmpty, leaves {
            var ending: [SpaceID: (SpaceArrangement) -> SpaceArrangement] =
                [:]
            rebase = { space, side in
                let left = closed.reduce(side) {
                    $0.removing($1, keepingSplits: keepsSplits)
                }
                // A close ends the live sizes too (#4236), or owes it.
                guard !keepsSplits, left != side,
                    !self.owesSizeCheck(of: space)
                else { return left }
                let end = ending[space] ?? self.endingEmptySizes(of: space)
                ending[space] = end
                return end(left)
            }
        } else if closed.isEmpty, opened.count == 1,
            let spawn = effects.spawnPlaced,
            opened.contains(spawn.window),
            now[spawn.window] == spawn.space,
            let live = after[spawn.space]
        {
            rebase = { space, side in
                space != spawn.space
                    ? side
                    : side.inserting(
                        spawn.window,
                        placement: spawn.placement,
                        anchor: spawn.anchor,
                        from: live
                    )
            }
        } else if closed.isEmpty, opened.count == 1,
            let back = effects.rankPlaced,
            opened.contains(back.window),
            now[back.window] == back.space,
            let live = after[back.space],
            let liveIndex = live.windows.firstIndex(of: back.window)
        {
            // A side the fold found takes the live slot, so the top
            // step meets live; an older one takes the rank among its
            // own windows.
            let found = fold.before[back.space]
            rebase = { space, side in
                space != back.space
                    ? side
                    : side.inserting(
                        back.window,
                        rank: side == found ? liveIndex : back.rank,
                        from: live
                    )
            }
        } else {
            return
        }
        let changed = Set(
            closed.compactMap { was[$0] } + opened.compactMap { now[$0] }
        )
        let original = layoutHistory.history
        var history = original
        // A Space whose history no longer sits at the pre-fold
        // arrangement already reads as unrecorded; one such Space
        // leaves every Space to its lazy clear, a linked step
        // spanning both.
        guard
            changed.allSatisfy({ space in
                fold.before[space].map { history.sits(space, at: $0) }
                    ?? false
            })
        else { return }
        history.rebase(rebase)
        // A plate fit's split is part of the open or close (#3822),
        // the event's own and any act's inside its handler.
        carryPlateFits(plateFit.eventFits, into: &history) { space in
            changed.contains(space)
                || fold.before[space].map { original.sits(space, at: $0) }
                    ?? false
        }
        layoutHistory.history = history
    }

    /// A native tab's rekey renames the window in every stored step
    /// and an open act's before (#3996): no membership changed.
    func rekeyLayoutHistory(_ old: WindowID, to new: WindowID) {
        layoutHistory.history.rekey(old: old, new: new)
        if var pending = layoutHistory.pending {
            for (space, side) in pending.before {
                pending.before[space] = side.rekeyed(old, to: new)
            }
            layoutHistory.pending = pending
        }
    }

    /// The one carrier of a plate fit into the undo history (#3822):
    /// re-tops each of `spaces` on its live sizing where `sat` says
    /// its history sat before the fit, so a stale one still clears.
    func carryPlateFits(
        _ spaces: Set<SpaceID>,
        into history: inout LayoutUndoStacks,
        where sat: (SpaceID) -> Bool
    ) {
        let live = layoutArrangements()
        for space in spaces where sat(space) {
            if let arrangement = live[space] {
                history.carrySizing(space, to: arrangement)
            }
        }
    }

    /// Notes whether `space`'s history sits at its arrangement as a
    /// fit finds it, ahead of the fit's write.
    func noteHistoryAtFit(_ space: SpaceID) {
        if let live = layoutArrangements()[space],
            layoutHistory.history.sits(space, at: live)
        {
            plateFit.satAtFit.insert(space)
        } else {
            plateFit.satAtFit.remove(space)
        }
    }

    private static func members(
        _ arrangements: [SpaceID: SpaceArrangement]
    ) -> [WindowID: SpaceID] {
        var out: [WindowID: SpaceID] = [:]
        for (space, arrangement) in arrangements {
            for window in arrangement.windows { out[window] = space }
        }
        return out
    }
}
