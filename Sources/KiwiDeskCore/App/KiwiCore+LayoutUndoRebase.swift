import Foundation

/// Layout undo across a window opening or closing (#3601): the
/// event fold rebases the stored steps instead of leaving them to
/// clear at the next undo. A window that closed or was minimized
/// (#3878) leaves every step; one placed by `new_window_placement`,
/// an un-minimize included, joins every step of its Space the way
/// it was placed. Any other membership change — a return by rank,
/// a track spawn, a hide, a move between Spaces — still clears
/// lazily, as #3515 ruled.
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
        case .windowCreated, .windowDestroyed, .appTerminated: break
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
        // A minimize leaves as a close does (#3878), its BSP splits
        // kept where the live store keeps them; a hide comes back
        // by rank.
        let isClose: Bool
        if case .appTerminated = fold.event {
            isClose = true
        } else {
            isClose = gone == .closed || gone == .minimized
        }
        let keepsSplits = gone.map { !$0.endsWindowRecords } ?? false
        let rebase: (SpaceID, SpaceArrangement) -> SpaceArrangement
        if !closed.isEmpty, opened.isEmpty, isClose {
            rebase = { _, side in
                closed.reduce(side) {
                    $0.removing($1, keepingSplits: keepsSplits)
                }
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
