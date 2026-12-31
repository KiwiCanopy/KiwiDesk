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
        // A `T` name is reused, so the windows remembered in one that
        // ends here return to no namesake (#4530).
        for id in temporaries
        where id.temporarySeriesNumber != nil
            && state.heldSpaces[id] == nil
        {
            state.forgetFilings(in: id)
            forgetSizes(of: id, under: liveArrangement)
        }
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

    /// The live temporary Spaces as a switch to an arrangement naming
    /// `declared` finds them, and the names it moved: each chance
    /// match is renamed first (#4530), so the hold takes it as any
    /// Space not named there. An empty one is the arrangement's Space
    /// from here on, so what was toggled in it ends. Runs under the
    /// departing arrangement, ahead of every incoming write.
    func temporariesParted(
        from declared: Set<SpaceID>
    ) -> (spaces: Set<SpaceID>, names: [SpaceID: SpaceID]) {
        let temporaries = Set(liveTemporarySpaces)
        var taken = declared.union(state.heldSpaces.keys)
            .union(state.workspaces.allSpaces.map(\.id))
            .union(expectingSpaces)
            .union(state.owedShortcutDrops)
        var names: [SpaceID: SpaceID] = [:]
        for space in state.workspaces.allSpaces
        where isChanceMatch(
            space.id,
            declared: declared,
            temporaries: temporaries
        ) {
            guard !withAwayMembers(space.windows, of: space.id).isEmpty
            else {
                forgetTilingToggles(of: space.id)
                forgetStackFlips(of: space.id)
                continue
            }
            let name = SpaceID.renamed(space.id, past: taken)
            taken.insert(name)
            names[space.id] = name
        }
        guard !names.isEmpty else { return (temporaries, [:]) }
        renameLiveSpaces(names, sparing: desktopsOfOthers())
        return (Set(liveTemporarySpaces), names)
    }

    /// The Desktops bound to another arrangement than the live one,
    /// whose memory names their own Spaces and not the live ones.
    private func desktopsOfOthers() -> Set<DesktopKey> {
        Set(
            desktopBindings.compactMap { key, binding in
                guard case .success(let pick) = boundProfile(of: binding),
                    .profile(pick.profile.name) != liveArrangement
                else { return nil }
                return key
            }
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

extension Dictionary where Key == SpaceID, Value == String {
    /// The icons with each renamed Space's under its new name.
    func renamed(_ names: [SpaceID: SpaceID]) -> Self {
        Dictionary(
            map { (names[$0.key] ?? $0.key, $0.value) },
            uniquingKeysWith: { first, _ in first }
        )
    }
}
