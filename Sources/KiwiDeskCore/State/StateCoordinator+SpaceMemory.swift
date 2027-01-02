import Foundation

/// Space memory accessors and provenance tracking (`StateCoordinator`, #1010).
extension StateCoordinator {
    /// The ranks alone, the shape `Space.insert(_:rank:ranks:)`
    /// takes.
    var departedRanks: [WindowID: Int] {
        departedSlots.mapValues(\.rank)
    }

    /// What a departed window takes back on its return (#1207,
    /// #1387): the slot it held and the break it had — one value,
    /// so every ender and the re-key carry both or neither.
    struct DepartedSlot: Sendable, Equatable {
        /// Past every row, and safe to count on from
        /// (`nextSlotRank`).
        static let last = Int.max / 2

        var rank: Int
        /// Read off `Space.breakProvenance` at each departure of
        /// the Space; for a window no longer in the row, the one
        /// copy.
        var trackBreak: Space.BreakProvenance
        /// The member `handTrackBreakToSuccessor` gave this head's
        /// break to at its departure. Consumed by the return's
        /// take-back and by the promotion, both of which refuse a
        /// holder that dropped the break meanwhile.
        var handedTo: WindowID?
        /// The sizes it left with (#4236); none on a member's record.
        var share: WindowShare?
        /// It left without a share of the row: a float no user made.
        var shareless = false
        /// The shared Scrolling column it left (#4619); none means
        /// one of its own.
        var column: ColumnID?

        init(
            rank: Int,
            trackBreak: Space.BreakProvenance = .member,
            handedTo: WindowID? = nil,
            share: WindowShare? = nil,
            column: ColumnID? = nil
        ) {
            self.rank = rank
            self.trackBreak = trackBreak
            self.handedTo = handedTo
            self.share = share
            self.column = column
        }
    }

    /// A filing by a user verb or drop while the cross-session
    /// match is open: no restore pass may undo it (#1385). Called
    /// by the user filing seams, `KiwiCore.addFocusedToSpace` and
    /// the trade's `fileTrade` (#2509), and by `pocketWindow`, since
    /// the pocket is the user's choice too (#4261).
    mutating func stampUserFiling(_ id: WindowID) {
        // A window the user filed is no titled rule's (#3341).
        titledRulePending[id] = nil
        guard crossSession.isOpen else { return }
        crossSession.placed.insert(id)
    }

    /// Records restored space association for untracked window
    /// (`rememberedSpaces`, #1010). A slot left from before is
    /// retired: only the restore's own ranking gives a `.restored`
    /// filing its slot (#3879).
    mutating func remember(_ id: WindowID, in space: SpaceID) {
        retireDepartureRecord(of: id)
        screenChangePlacements[id] = nil
        rememberedSpaces[id] = .restored(space)
    }

    /// Records the rank of every member of `space` as `id` departs
    /// it (#1207): each one's index today, raised past every
    /// sibling that already departed this space ahead of it — a
    /// burst folds one window at a time, so the index alone would
    /// read 0 for each. The stayers are re-ranked too, so a member
    /// that never departs (a carried sticky) ranks by where it
    /// sits rather than by a rank from an earlier departure.
    mutating func rememberDepartedSlot(
        of id: WindowID,
        in space: SpaceID
    ) {
        guard let members = workspaces[space]?.windows,
            members.contains(id)
        else { return }
        let departed = departedSlots.filter { entry in
            windows[entry.key] == nil
                && rememberedSpaces[entry.key]?.space == space
        }.values.map(\.rank)
        // One out of the pocket keeps its old place vacant too.
        let pocketed = pocket.compactMap {
            $0.place?.space == space && $0.window != id
                ? $0.place?.rank : nil
        }
        let vacated = (departed + pocketed).sorted()
        for (index, member) in members.enumerated() {
            var rank = index
            for sibling in vacated where sibling <= rank {
                rank += 1
            }
            departedSlots[member] = DepartedSlot(
                rank: rank,
                trackBreak: workspaces[space]?
                    .breakProvenance(of: member) ?? .member,
                column: workspaces[space]?.sharedColumns[member]
            )
        }
        // The removal about to follow hands `id`'s own break on;
        // the record names the holder ahead of it.
        let holder = workspaces[space]?.handOffTarget(of: id)
        // Free to take it, so any older loan to it is over (#4236).
        if let holder { forgetLoans(to: holder) }
        departedSlots[id]?.handedTo = holder
        let shareless = !holdsShare(id, in: space)
        departedSlots[id]?.shareless = shareless
        rememberShare(of: id, in: space)
    }

    /// Re-points an AWAY window's remembered Space at the one the
    /// incoming profile records for it (#1248), keeping the kind:
    /// a watched departure stays `.departed`, a boot-seeded
    /// `.restored` filing stays restored — the population most
    /// likely to be away across a switch is the one a restart
    /// seeded, so it cannot be the case this skips.
    ///
    /// A same-space call is REFUSED rather than made a silent
    /// no-op: the rank goes with the move (it means something
    /// only in the Space it was taken in), so redirecting a
    /// window to where it already is would spend its #1207 return
    /// slot for nothing, on every switch.
    ///
    /// `redirectDeparture` is #1150's own door, for `.departed` alone.
    @discardableResult
    mutating func refileAway(
        of id: WindowID,
        to space: SpaceID
    ) -> Bool {
        guard let current = rememberedSpaces[id],
            current.space != space
        else { return false }
        rememberedSpaces[id] = current.moved(to: space)
        retireRefiledRecord(of: id)
        return true
    }

    /// Files an away window a Desktop move took (#3034): the named
    /// Space, else its own, else `home`. Always `.departed`: the
    /// user moved it, so the #1010 net answers its arrival, and no
    /// tiled frame is owed, and a screen change's note ends (#4451).
    /// A hand float's record stays, since the
    /// arrival reads the float from it (#1864).
    mutating func fileAwayMove(
        _ id: WindowID,
        named: SpaceID?,
        home: SpaceID?
    ) {
        let current = rememberedSpaces[id]?.space
        guard let space = named ?? current ?? home else { return }
        if current != space { retireRefiledRecord(of: id) }
        rememberedSpaces[id] = .departed(space)
        screenChangePlacements[id] = nil
        if restoredFrames[id]?.floating != true { restoredFrames[id] = nil }
    }

    /// A head gone for good makes its hand-off permanent (#1387):
    /// the holder its link names keeps the break by right — live,
    /// in the Space (`Space.promoteHandedBreak`); away, on its
    /// record — or its next return would leave the break on the
    /// member behind it. Consumes the link. The gone handler's
    /// `.closed` arm promotes without retiring — the record then
    /// ends at the return, which drops it unread (#1561), or at a
    /// later ender; every other ender takes `retireDepartureRecord`.
    mutating func promoteHandedSuccessor(of id: WindowID) {
        guard let holder = departedSlots[id]?.handedTo else { return }
        departedSlots[id]?.handedTo = nil
        handColumnOver(to: holder, share: departedSlots[id]?.share)
    }

    /// The column goes to `holder` for good, its width with it where
    /// the head's `share` kept that for an away holder (#4236).
    mutating func handColumnOver(to holder: WindowID, share: WindowShare?) {
        // Out of the pocket it can hold a second loan, in its row.
        let holdsLive =
            workspaces.space(of: holder).flatMap { workspaces[$0] }?
            .breakProvenance(of: holder) == .handed
        if !holdsLive, let index = pocketIndex(of: holder),
            pocket[index].place?.trackBreak == .handed
        {
            pocket[index].place?.trackBreak = .head
            guard let width = share?.trackWeight,
                let mode = share?.mode
            else { return }
            var owed =
                pocket[index].place?.share ?? WindowShare(mode: mode)
            owed.trackWeight = width
            pocket[index].place?.share = owed
            return
        }
        if windows[holder] == nil, let share, share.trackWeight != nil,
            departedSlots[holder]?.trackBreak == .handed
        {
            var owed =
                departedSlots[holder]?.share ?? WindowShare(mode: share.mode)
            owed.trackWeight = share.trackWeight
            departedSlots[holder]?.share = owed
        }
        promoteHandedBreak(heldBy: holder)
    }

    /// The holder's half of the promotion: live, in its Space;
    /// away, on its own record.
    mutating func promoteHandedBreak(heldBy holder: WindowID) {
        if windows[holder] != nil,
            let space = workspaces.space(of: holder)
        {
            workspaces.withSpace(space) {
                $0.promoteHandedBreak(of: holder)
            }
        } else if departedSlots[holder]?.trackBreak == .handed {
            departedSlots[holder]?.trackBreak = .head
        }
    }

    /// Re-points every remembered window of `old` at `new` — a
    /// held Space renumbered whole (#1669), including a window that
    /// is not up, such as a hidden app's. The kind, the #1207 rank
    /// and the break's provenance stay, since the row's order and
    /// its live members' breaks move with it (#4338). `new` must
    /// name no remembered row, or two rank families merge — the
    /// renumber counts remembered ids taken.
    mutating func renameRememberedSpace(
        _ old: SpaceID,
        to new: SpaceID
    ) {
        for (id, memory) in rememberedSpaces where memory.space == old {
            rememberedSpaces[id] = memory.moved(to: new)
        }
    }

    /// Ends every filing in `space`, which is gone: its windows come
    /// back as new ones do (#4530).
    mutating func forgetFilings(in space: SpaceID) {
        for id in rememberedSpaces.keys
        where rememberedSpaces[id]?.space == space {
            rememberedSpaces[id] = nil
            restoredFrames[id] = nil
            unjudgedFilings.remove(id)
            departedOwners[id] = nil
            retireDepartureRecord(of: id)
        }
    }

    /// The ONE ender of a departure record (#1387): promotes the
    /// holder the record names, then drops it. A bare
    /// `departedSlots[id] = nil` beside a call site is how an
    /// ender skipped the promotion (`DepartedSlotRetireSeamTests`).
    mutating func retireDepartureRecord(of id: WindowID) {
        promoteHandedSuccessor(of: id)
        departedSlots[id] = nil
    }

    /// Retires the record of an away window filed in another Space:
    /// the rank means nothing there, but a float no user made still
    /// holds no share of the row (#4236).
    private mutating func retireRefiledRecord(of id: WindowID) {
        let shareless = departedSlots[id]?.shareless == true
        retireDepartureRecord(of: id)
        guard shareless else { return }
        departedSlots[id] = DepartedSlot(rank: DepartedSlot.last)
        departedSlots[id]?.shareless = true
    }

    /// Marks a departure as a CLOSE (#1414), on the gone handler's
    /// classification; only a departed or pocket window can carry
    /// it, so a minimize or an unfiled removal marks nothing.
    mutating func rememberClosedDeparture(_ id: WindowID) {
        var departed: SpaceID?
        if case .departed(let space)? = rememberedSpaces[id] {
            departed = space
        }
        // A pocketed window is in no Space; its re-show is a close
        // return too, which a Pocket key claims (#2867).
        guard departed != nil || pocketPhase(of: id) != nil else {
            return
        }
        closedDepartures.insert(id)
        departedOwners[id] = nil
        // A close is no Desktop departure: its maximize ends (#2448).
        if let space = departed,
            workspaces[space]?.maximized?.window == id
        {
            workspaces.withSpace(space) { $0.maximized = nil }
        }
    }

    /// Retires a window gone for good — closed while away (#1146),
    /// or its app's exit while away or hidden (#3988): the ledger
    /// entry and the two #1207 records it was read with.
    mutating func forgetGoneForGood(_ id: WindowID) {
        awayWindows[id] = nil
        rememberedSpaces[id] = nil
        screenChangePlacements[id] = nil
        closedDepartures.remove(id)
        departedOwners[id] = nil
        unjudgedFilings.remove(id)
        restoredFrames[id] = nil
        endWindowRecords(of: id)
        emptyPocket(id)  // after the records, as a close does (#2446)
        retireDepartureRecord(of: id)
    }

    /// Drops a `.restored` or `.minimized` filing whose window is
    /// gone for good (#1646): the memory and the frame owed at its
    /// arrival.
    mutating func forgetRestoredFiling(of id: WindowID) {
        guard let memory = rememberedSpaces[id] else { return }
        if case .departed = memory { return }
        rememberedSpaces[id] = nil
        restoredFrames[id] = nil
        unjudgedFilings.remove(id)
        departedOwners[id] = nil  // #4042
        // A carried slot goes with its filing (#2907).
        retireDepartureRecord(of: id)
    }

    /// Clears all remembered space associations (`CGWindowID`, #634).
    public mutating func forgetRememberedSpaces() {
        rememberedSpaces = [:]
        screenChangePlacements = [:]
        closedDepartures = []
        departedOwners = [:]
        unjudgedFilings = []
        titledRulePending = [:]
        restoredFrames = [:]
        departedSlots = [:]
        awayWindows = [:]
    }

    /// The Space an untracked window will come back to; none for a
    /// minimized one, whose row `minimizedFrom` names (#4236).
    func rememberedSpace(of id: WindowID) -> SpaceID? {
        rememberedSpaces[id]?.returnsTo
    }
}
