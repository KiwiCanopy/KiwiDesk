import Foundation

/// The PROFILE axis of #1230 — the one door onto "whose Spaces
/// are live, and what did the last profile leave behind".
/// `ProfileSpacesSeamTests` pins that `profilePartitioning` is
/// reached only from here and its four enders.
///
/// The Desktop axis is `KiwiCore+DesktopSpaces.swift`, which
/// carries the argument for why one is stored and the other
/// never is — the discriminator being WHEN a record is
/// authoritative. Different subjects that merely rhyme: folding
/// them would give the stored half the unstored half's
/// lifetime.
extension KiwiCore {
    /// Files the live Spaces under the live arrangement — the
    /// saved profile `profiles.currentName` names, or the composed
    /// Standard (#1829) — so every verb that moves it files first
    /// and moves second — profiles-adoption.md ▸ "Whose arrangement is
    /// live" (#1249). A session that has applied nothing files
    /// nothing.
    func recordLivePartitioning() {
        state.profilePartitioning.record(
            livePartitioning,
            as: liveArrangement
        )
    }

    /// Each live Space's members as the record keeps them: the
    /// row, the up away windows by rank, then every window filed
    /// there that has not arrived — the snapshot's own
    /// `pendingFilings(in:)` set, so a restored filing or a parked
    /// away window comes back to its Space after a switch away and
    /// back (#2015).
    private var livePartitioning: [Space] {
        capturedSpaces.map { space in
            let members = withAwayMembers(space.windows, of: space.id)
            let pending = state.pendingFilings(in: space.id)
                .filter { !members.contains($0) }
            return Space(id: space.id, windows: members + pending)
        }
    }

    /// Every arrangement's record for the session snapshot
    /// (#1802, #1829), the live one filed fresh — on a copy, since
    /// the live record is written only as it goes inactive. A
    /// relaunch under ANOTHER arrangement then still knows the one
    /// live at the quit.
    func partitioningForSnapshot() -> StateSnapshot.ArrangementRecords? {
        var carried = state.profilePartitioning
        carried.record(livePartitioning, as: liveArrangement)
        let records = carried.records
        return records.isEmpty ? nil : .init(records)
    }

    /// Boot adopts the previous session's records after the
    /// replay (#1802) — after the boot apply too, which must not
    /// read a carried record as a switch and prune. A record for
    /// a profile no longer on disk is dropped: it could never be
    /// restored, and a new profile of that name is not it. An
    /// empty listing is not proof — an unreadable directory lists
    /// empty too — so it drops nothing, and a Standard's record is
    /// always kept, since a built-in cannot be deleted (#1829).
    func adoptCarriedPartitioning(from session: StateSnapshot) {
        guard let carried = session.arrangementRecords?.records,
            !carried.isEmpty
        else { return }
        let saved = Set(profiles.list())
        let kept = carried.filter { arrangement, _ in
            guard case .profile(let name) = arrangement,
                !saved.isEmpty
            else { return true }
            return saved.contains(name)
        }
        state.profilePartitioning.adopt(kept)
        onLog(
            "restore: carried the Space records of "
                + "\(kept.count) arrangement(s)"
        )
    }

    /// Files the outgoing arrangement's partitioning before the
    /// space set is rebuilt. Returns whether this apply is a
    /// CHANGE, so the caller gates the prune and the restore on
    /// one answer.
    ///
    /// A re-apply of the LIVE arrangement, or the session's
    /// first, files nothing and restores nothing — neither a
    /// monitor reconnect nor boot may revert what is on screen.
    ///
    /// `apply(profile:)` and `apply(composed:)` gate the hold, the
    /// prune and the restore on the answer; the session sizes keep
    /// across it, filed by arrangement (#53, #2921). A step that
    /// must follow an arrangement change on both doors — #1790's
    /// hold of what the incoming arrangement does not name — gates
    /// on this same answer, never a test of its own.
    func recordOutgoingPartitioning(
        before incoming: HeldOrigin.Arrangement
    ) -> Bool {
        guard
            state.profilePartitioning.isSwitch(
                to: incoming,
                from: liveArrangement
            )
        else { return false }
        recordLivePartitioning()
        return true
    }

    /// Every arrangement's Space whose record names `window` (#4236).
    func arrangementsRemembering(
        _ window: WindowID
    ) -> [(HeldOrigin.Arrangement, SpaceID)] {
        state.profilePartitioning.records.flatMap { arrangement, spaces in
            spaces.filter { $0.value.contains(window) }
                .map { (arrangement, $0.key) }
        }
    }

    /// A saved profile's entry to the two calls around it.
    func recordOutgoingPartitioning(before profile: Profile) -> Bool {
        recordOutgoingPartitioning(before: .profile(profile.name))
    }

    func restoreProfilePartitioning(
        of profile: Profile
    ) -> RestoreFollow? {
        restorePartitioning(
            of: .profile(profile.name),
            declaring: profile.declaredSpaces
        )
    }

    /// A composed Standard's entry to the restore (#1829).
    func restoreStandardPartitioning(
        _ composed: ProfileComposition.Composed
    ) -> RestoreFollow? {
        restorePartitioning(
            of: .standard(composed.sourceName),
            declaring: Set(composed.spaces)
        )
    }

    /// The one profile WRITE door (#1249). `ProfileManager.save`
    /// makes its argument current, so the outgoing name is gone
    /// the moment it returns; the filing has to precede it.
    ///
    /// Unconditional rather than a caller's choice: saving a live
    /// Standard files it under the Standard, whose arrangement is
    /// going inactive, so no exit has anything to decide.
    ///
    /// The saved profile claims the connected combination it now
    /// holds (#1530); returns the profiles that lost it.
    ///
    /// `applying` runs once the file is written and before the
    /// adoption, so a write that throws has changed nothing live
    /// (#4072). A claim that throws is a `ProfileClaimFailed`: the
    /// profile itself landed.
    @discardableResult
    func saveProfile(
        _ profile: Profile,
        applying: () -> Void = {}
    ) throws -> [String] {
        try profiles.save(profile) {
            applying()
            recordLivePartitioning()
        }
        return try claimLiveSet(heldBy: profile)
    }

    /// Forwards every window of `space` into `fallback` and drops
    /// the Space — membership, the display-crossing re-anchor
    /// (#444) and the re-file record (#1177) in one step. The ONE
    /// forwarding primitive: the prune and `delete_space` both
    /// take it (`SpaceForwardingSeamTests`), since a hand copy of
    /// the step list is how the record went missing from one.
    func forwardWindows(of space: SpaceID, to fallback: SpaceID) {
        oweShortcutDropIfLiveOnly(space)  // #1827
        for window in state.workspaces[space]?.windows ?? [] {
            state.workspaces.add(window, to: fallback)
            // A later `resolveSpaceDisplays` moving the fallback
            // re-translates from the seeded capture, so the order
            // composes.
            reanchorFloat(window, to: fallback)
            refiledWindows.insert(window)
        }
        state.workspaces.removeSpace(space)
        state.temporaryArmed.remove(space)
        // Or an apply keeps a pruned temporary Space's (#4138).
        spacePins[space] = nil
        forgetTilingToggles(of: space)  // #3008
        spaceHistory.trails.forget(space)  // #1655
        spaceHistory.lastSwitch.forget(space)  // #3821
        tiler.forgetMonocleShown(space: space)  // #4001
        forgetHonoredFocus(of: space)  // #4001
        forgetStackFlips(of: space)  // #2771
        forgetDroppedSessionRatios(of: space)  // #2921
        forgetSizeChecks(of: space)  // #4236
        forgetMinimizedPlaces(of: space)  // #4236
        layoutHistory.history.clear(space)  // #3515
        heldScreenCalls.removeAll { $0.pinnedSpace == space }  // #3631
        forgetHealSeed(space)  // #3807
        lineups.dropTemporaryCells(of: [space])  // #4234
    }

    /// Puts the incoming profile's own windows back in its own
    /// Spaces.
    ///
    /// Runs AFTER the hold and the prune, so the order is the
    /// landing rule (#1230, #1790): a Space the new profile does
    /// not name was held, or forwarded into its `fallback_space`
    /// where no return could take it, and this moves back only
    /// what that profile remembers. A window it has never seen —
    /// opened while another profile was up — therefore stays in
    /// the held Space, or where the prune put it.
    ///
    /// Only LIVE windows MOVE: a remembered id can belong to a
    /// window since closed, or to one sitting on an away Desktop
    /// (#1146), and inserting either would put a phantom in the
    /// row. Those take the other half — their remembered Space is
    /// re-filed to this profile's, since it is what places them
    /// if they come back and it answers once across every profile
    /// (#1248, `refileAway`).
    ///
    /// A remembered Space the profile no longer declares is
    /// skipped rather than re-created: the prune just dropped it,
    /// and `WorkspaceManager.add` would silently `ensureSpace` it
    /// back into a set the profile is authoritative over.
    ///
    /// A window ALREADY in its remembered Space is left where it
    /// sits: the record is a membership, the live row the order
    /// authority (#1387, profiles-adoption.md).
    ///
    /// A window in a held Space is placed like any other: the
    /// record outranks the hold, which keeps only what this
    /// arrangement never saw (#1790, reversing #1728). One already
    /// in this very Space under its held number stays for
    /// `refileHeldSpaces`.
    ///
    /// Returns the follow it owes where it emptied the active Space
    /// of its focus (#3191), which the apply pays after its pass.
    func restorePartitioning(
        of arrangement: HeldOrigin.Arrangement,
        declaring declared: Set<SpaceID>
    ) -> RestoreFollow? {
        guard
            let remembered = state.profilePartitioning.remembered(
                for: arrangement
            )
        else { return nil }
        let active = state.workspaces.activeSpace
        let activeFocus = active.flatMap { state.workspaces[$0]?.focused }
        // `WorkspaceManager.add` calls `remove` first, which nils
        // both focus trackers when the moved window holds them
        // (`moveWindow` re-establishes focus for exactly this
        // reason). Restoring the profile's arrangement must not
        // cost the focus ring its anchor or destroy the one-deep
        // close-return candidate (borders-ring.md), so they
        // are captured and re-asserted around the moves.
        let heldFocus = state.workspaces.lastFocused
        let heldCandidate = state.workspaces.focusReturnCandidate
        var heldSpaceFocus: [SpaceID: WindowID] = [:]
        for space in state.workspaces.allSpaces {
            heldSpaceFocus[space.id] = space.focused
        }
        var moved = 0
        var refiled = 0
        for space in SpaceID.numericLexicalSorted(
            Array(remembered.keys)
        ) {
            guard declared.contains(space),
                state.workspaces[space] != nil
            else { continue }
            for window in remembered[space] ?? [] {
                guard state.windows[window] != nil else {
                    // Not in state: away on another Desktop, or
                    // closed and still remembered (a close return
                    // discards the memory, #1561, so this serves
                    // the away case). Its remembered Space is what
                    // places it if it comes back,
                    // and that memory answers once across every
                    // profile — so re-point it, or the profile's
                    // record loses to it (#1248).
                    // A minimized one's place stays where it left it
                    // (#4236).
                    if state.minimizedFrom(window) == nil,
                        state.refileAway(of: window, to: space)
                    {
                        refiled += 1
                    }
                    continue
                }
                let from = state.workspaces.space(of: window)
                // The pocketed window stays in the slot (#2446).
                guard from != space, !state.isPocketed(window)
                else { continue }
                if let from {
                    // It goes home with its whole row (#4422).
                    guard
                        !bringsRowHome(
                            from,
                            to: space,
                            declared: declared,
                            into: arrangement
                        )
                    else { continue }
                    state.returnLentWidth(heldBy: window, in: from)
                }
                state.workspaces.add(window, to: space)
                // A float crossing displays must re-anchor
                // (#444): membership alone never moves it, since
                // no layout frame is computed for a float. The
                // same pairing `pruneSpaces` makes twenty lines
                // away, and every other cross-space move site.
                reanchorFloat(window, to: space)
                // Its frame is the other Space's layout's (#1177).
                refiledWindows.insert(window)
                moved += 1
            }
        }
        state.workspaces.restoreFocusTrackers(
            lastFocused: heldFocus,
            candidate: heldCandidate,
            spaceFocus: heldSpaceFocus
        )
        if moved > 0 || refiled > 0 {
            onLog(
                "\(arrangement.logLabel): restored \(moved) "
                    + "window(s) to their own Spaces"
                    + (refiled > 0
                        ? ", re-filed \(refiled) absent" : "")
            )
        }
        return restoreFollow(focused: activeFocus, leaving: active)
    }

    /// What an arrangement left in this session — its sizes
    /// (#2921), its #1230 partitioning and, for a profile, its
    /// app-wide capture (#1975) — dropped once its file is deleted
    /// or rebuilt (#3754), so none of it comes back over the next.
    func forgetArrangementSession(_ arrangement: HeldOrigin.Arrangement) {
        forgetSessionRatios(under: arrangement)
        forgetSizeChecks(under: arrangement)  // #4236
        state.profilePartitioning.forget(arrangement)
        if case .profile(let name) = arrangement {
            forgetAppWideCapture(of: name)
        }
    }
}
