import Foundation

/// The apply doors' ways into the hold (#1507, #1790): a switch's
/// hold-and-prune, and the hold and return the monitor-change arms
/// that keep the live profile owe with no apply. Writes no
/// `heldSpaces` — that stays `KiwiCore+HeldSpaces.swift`'s.
extension KiwiCore {
    /// A switch into an arrangement declaring `declared` (#1507,
    /// #1790): what it does not name and that still holds windows is
    /// held for the arrangement it leaves, and every other Space it
    /// does not name drops. Both apply doors take this one pair.
    func holdAndPrune(
        declared: Set<SpaceID>,
        orderedBy order: [SpaceID],
        icons: [SpaceID: String],
        temporaries: Set<SpaceID>,
        preferring fallback: SpaceID? = nil
    ) {
        holdDepartingSpaces(
            declared: declared,
            icons: icons,
            temporaries: temporaries
        )
        // An empty temporary Space whose number the arrangement
        // declares is its Space now, held or dropped by nothing
        // here (#4234). A held one still under that number comes
        // home to it, and stays the lineup's.
        lineups.dropTemporaryCells(
            of: declared.subtracting(state.heldSpaces.keys)
        )
        pruneSpaces(
            keeping: declared.union(state.heldSpaces.keys),
            orderedBy: order,
            preferring: fallback
        )
    }

    /// The monitor-change arms that keep the live profile run no
    /// apply, so they hold its temporary Spaces whose screen went
    /// (#3802) and send its held Spaces home here — reclaim,
    /// re-file and the returning mode, as an apply would.
    func returnHeldSpacesWithoutApply(to profile: Profile) {
        let temporaries = Set(liveTemporarySpaces)
        holdDepartingSpaces(
            declared: profile.declaredSpaces,
            icons: tiler.settings.spaceIcons,
            temporaries: temporaries,
            goneOnly: true
        )
        guard !state.heldSpaces.isEmpty else { return }
        let arrangement = HeldOrigin.Arrangement.profile(profile.name)
        reclaimHeldNames(
            declared: profile.declaredSpaces,
            into: arrangement
        )
        for id in refileHeldSpaces(
            declared: profile.declaredSpaces,
            into: arrangement
        ) {
            let mode = profile.spaceModes[id] ?? .bsp
            setSpaceMode(id, mode, keepingSizes: true)
        }
    }
}
