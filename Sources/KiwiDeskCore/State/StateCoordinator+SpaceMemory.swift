import Foundation

/// Space memory accessors and provenance tracking (`StateCoordinator`, #1010).
extension StateCoordinator {
    /// The ranks alone, the shape `Space.insert(_:rank:ranks:)`
    /// takes.
    var departedRanks: [WindowID: Int] {
        departedSlots.mapValues(\.rank)
    }

    /// Tracks origin and provenance of remembered window space associations
    /// (`StateSnapshot.adopt`, #1010).
    enum SpaceMemory: Sendable, Equatable {
        /// Window departure observed by destroy fold.
        case departed(SpaceID)
        /// Filed from session snapshot before window discovery.
        case restored(SpaceID)

        var space: SpaceID {
            switch self {
            case .departed(let space), .restored(let space):
                return space
            }
        }
    }

    /// What a departed window takes back on its return (#1207,
    /// #1387): the slot it held and the break it had — one value,
    /// so every ender and the re-key carry both or neither.
    struct DepartedSlot: Sendable, Equatable {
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

        init(
            rank: Int,
            trackBreak: Space.BreakProvenance = .member,
            handedTo: WindowID? = nil
        ) {
            self.rank = rank
            self.trackBreak = trackBreak
            self.handedTo = handedTo
        }
    }

    /// A filing by a user verb or drop while the cross-session
    /// match is open: no restore pass may undo it (#1385). Called
    /// by the user filing seams, `KiwiCore.addFocusedToSpace` and
    /// the trade's `fileTrade` (#2509).
    mutating func stampUserFiling(_ id: WindowID) {
        // A window the user filed is no titled rule's (#3341).
        titledRulePending[id] = nil
        guard crossSession.isOpen else { return }
        crossSession.placed.insert(id)
    }

    /// Records restored space association for untracked window
    /// (`rememberedSpaces`, #1010).
    mutating func remember(_ id: WindowID, in space: SpaceID) {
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
                && rememberedSpaces[entry.key] == .departed(space)
        }.values.map(\.rank).sorted()
        for (index, member) in members.enumerated() {
            var rank = index
            for sibling in departed where sibling <= rank {
                rank += 1
            }
            departedSlots[member] = DepartedSlot(
                rank: rank,
                trackBreak: workspaces[space]?
                    .breakProvenance(of: member) ?? .member
            )
        }
        // The removal about to follow hands `id`'s own break on;
        // the record names the holder ahead of it.
        departedSlots[id]?.handedTo =
            workspaces[space]?.handOffTarget(of: id)
    }

    /// Re-files a departure the destroy fold just recorded under
    /// the Space an explicit Desktop-move target named (#1150).
    /// It writes `rememberedSpaces` outside a fold, and is safe as
    /// one because it runs in the same synchronous arm as that
    /// fold, before any reader:
    /// `forgetGoneWindow` reads nothing of it, and the away
    /// ledger files the NATIVE Space.
    /// The `.departed` memory takes the name and the slot record
    /// is retired, a rank meaning something only in the Space it
    /// was taken in; rankless, the create fold's spawn placement
    /// is the authority for where the return lands, and the away
    /// merge (`withAwayMembers`) previews it LAST, which may
    /// differ. A KiwiHub swap's `trade` exchanges records instead
    /// (#2884): the window's own record passes to the partner while
    /// the partner is still away and remembered in the Space it
    /// left, so the partner returns into its slot, break included,
    /// and the window takes the partner's record from the named
    /// Space. False, and a no-op, for anything but a `.departed`
    /// record — a minimize, a close, a `.restored` filing.
    @discardableResult
    mutating func redirectDeparture(
        of id: WindowID,
        to space: SpaceID,
        trade: PendingSpaceAssignment.Trade? = nil
    ) -> Bool {
        guard case .departed(let left)? = rememberedSpaces[id] else {
            return false
        }
        rememberedSpaces[id] = .departed(space)
        if let partner = trade?.partner, windows[partner] == nil,
            rememberedSpaces[partner]?.space == left,
            let own = departedSlots.removeValue(forKey: id)
        {
            departedSlots[partner] = own
        } else {
            retireDepartureRecord(of: id)
        }
        if let slot = trade?.slot { departedSlots[id] = slot }
        return true
    }

    /// Takes `id`'s departure record out WITHOUT promoting its
    /// holder: a KiwiHub swap hands it whole to the window taking
    /// the slot (#2884), or gives it back through
    /// `restoreDepartureRecord`.
    mutating func takeDepartureRecord(
        of id: WindowID
    ) -> DepartedSlot? {
        departedSlots.removeValue(forKey: id)
    }

    /// Puts back a record `takeDepartureRecord` took.
    mutating func restoreDepartureRecord(
        _ slot: DepartedSlot?,
        of id: WindowID
    ) {
        if let slot { departedSlots[id] = slot }
    }

    /// Re-points an AWAY window's remembered Space at the one the
    /// incoming profile records for it (#1248) — or at the Space a
    /// `gather` hop brings it into (#1510), whose arrival carries
    /// the frame macOS kept for it like any return — keeping the kind:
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
    /// `redirectDeparture` stays separate: it answers #1150's
    /// explicit Desktop-move target, is
    /// `.departed`-only by ruling, and runs in the destroy fold's
    /// own arm.
    @discardableResult
    mutating func refileAway(
        of id: WindowID,
        to space: SpaceID
    ) -> Bool {
        guard let current = rememberedSpaces[id],
            current.space != space
        else { return false }
        switch current {
        case .departed: rememberedSpaces[id] = .departed(space)
        case .restored: rememberedSpaces[id] = .restored(space)
        }
        retireDepartureRecord(of: id)
        return true
    }

    /// Files an away window a Desktop move took (#3034): the named
    /// Space, else its own, else `home`. Always `.departed`: the
    /// user moved it, so the #1010 net answers its arrival, and no
    /// tiled frame is owed. A hand float's record stays, since the
    /// arrival reads the float from it (#1864).
    mutating func fileAwayMove(
        _ id: WindowID,
        named: SpaceID?,
        home: SpaceID?
    ) {
        let current = rememberedSpaces[id]?.space
        guard let space = named ?? current ?? home else { return }
        if current != space { retireDepartureRecord(of: id) }
        rememberedSpaces[id] = .departed(space)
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
    /// is not up, such as a hidden app's. The kind and the #1207
    /// rank stay, since the row's ORDER moves with it; the break
    /// provenance resets, since the move drops the live members'
    /// breaks too. `new` must name no remembered row, or two rank
    /// families merge — the renumber counts remembered ids taken.
    mutating func renameRememberedSpace(
        _ old: SpaceID,
        to new: SpaceID
    ) {
        for (id, memory) in rememberedSpaces where memory.space == old {
            switch memory {
            case .departed: rememberedSpaces[id] = .departed(new)
            case .restored: rememberedSpaces[id] = .restored(new)
            }
            departedSlots[id]?.trackBreak = .member
            departedSlots[id]?.handedTo = nil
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
        hiddenDepartures.remove(id)
        // A close is no Desktop departure: its maximize ends (#2448).
        if let space = departed,
            workspaces[space]?.maximized?.window == id
        {
            workspaces.withSpace(space) { $0.maximized = nil }
        }
    }

    /// Retires a window closed while away (#1146): the ledger
    /// entry and the two #1207 records it was read with.
    mutating func forgetAway(_ id: WindowID) {
        awayWindows[id] = nil
        rememberedSpaces[id] = nil
        closedDepartures.remove(id)
        hiddenDepartures.remove(id)
        unjudgedFilings.remove(id)
        restoredFrames[id] = nil
        endWindowRecords(of: id)
        retireDepartureRecord(of: id)
    }

    /// Drops a `.restored` filing whose window is gone for good
    /// (#1646): the memory and the frame owed at its arrival.
    mutating func forgetRestoredFiling(of id: WindowID) {
        guard case .restored? = rememberedSpaces[id] else { return }
        rememberedSpaces[id] = nil
        restoredFrames[id] = nil
        unjudgedFilings.remove(id)
        // A carried slot goes with its filing (#2907).
        retireDepartureRecord(of: id)
    }

    /// Clears all remembered space associations (`CGWindowID`, #634).
    public mutating func forgetRememberedSpaces() {
        rememberedSpaces = [:]
        closedDepartures = []
        hiddenDepartures = []
        unjudgedFilings = []
        titledRulePending = [:]
        restoredFrames = [:]
        departedSlots = [:]
        awayWindows = [:]
    }

    /// Retrieves remembered space identifier for untracked window.
    func rememberedSpace(of id: WindowID) -> SpaceID? {
        rememberedSpaces[id]?.space
    }
}
