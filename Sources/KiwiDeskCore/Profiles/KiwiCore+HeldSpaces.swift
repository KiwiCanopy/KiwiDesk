import Foundation

/// Held Spaces (#1507, #1790): a switch keeps each Space the
/// incoming arrangement does not name, and that still holds
/// windows, instead of forwarding its windows into the incoming
/// profile's fallback. The ruling is on the issues and in
/// `docs/design-decisions.md`.
extension KiwiCore {
    /// Marks the departing Spaces the prune must keep. A Space
    /// that holds windows (live or away) and lived on a screen no
    /// longer connected — its pin, else the screen
    /// `settlingScreens` recorded at the report, which reaches a
    /// Main-role or auto-placed Space — or that `holdsUnnamed`
    /// takes though its screen stayed, is held under its own name,
    /// or under the next number past every live one where the
    /// incoming profile declares that name or the held order
    /// needs it (#1664). Runs before the prune and any pin
    /// adoption, while `spacePins`, `icons` and `liveArrangement`
    /// are still the departing arrangement's. `goneOnly` limits it
    /// to `temporaries` whose screen is no longer connected.
    func holdDepartingSpaces(
        declared: Set<SpaceID>,
        icons: [SpaceID: String],
        temporaries: Set<SpaceID>,
        goneOnly: Bool = false
    ) {
        let candidates: [(Space, String)] = state.workspaces.allSpaces
            .compactMap { space in
                guard state.heldSpaces[space.id] == nil,
                    !goneOnly || temporaries.contains(space.id),
                    let screen = spacePins[space.id]
                        ?? state.settlingScreens[space.id]
                        ?? shownScreen(of: space.id),
                    !isConnected(screenKey: screen)
                        || !goneOnly
                            && holdsUnnamed(
                                space.id,
                                declared: declared,
                                temporaries: temporaries
                            ),
                    !withAwayMembers(space.windows, of: space.id).isEmpty
                else { return nil }
                return (space, screen)
            }
        // A number is taken while something still needs it: the
        // incoming declaration, a hold, a Space with windows, a
        // window remembered there. An EMPTY Space the prune is
        // about to drop frees its number (#1790).
        let taken = declared.union(state.heldSpaces.keys)
            .union(state.owedShortcutDrops)
            .union(
                state.workspaces.allSpaces.map(\.id)
                    .filter { !spaceHoldsNothing($0) }
            )
            .union(expectingSpaces)
        let names = Self.orderedHeldNames(
            candidates.map(\.0.id),
            taken: taken,
            mustMove: declared.contains
        )
        var focus = heldFocusTrackers()
        for ((space, screen), id) in zip(candidates, names) {
            // A temporary one comes back temporary (#1790).
            let origin = HeldOrigin(
                name: space.id,
                screen: screen,
                icon: icons[space.id],
                arrangement: liveArrangement,
                temporary: temporaries.contains(space.id) ? true : nil
            )
            if id != space.id {
                // An empty Space under that number goes first, or
                // the held one would wear its mode.
                if state.workspaces[id] != nil {
                    forwardWindows(of: id, to: space.id)
                }
                moveMembers(
                    of: space.id,
                    to: id,
                    under: origin.arrangement
                )
                focus.spaceFocus[id] = space.focused
            }
            state.heldSpaces[id] = origin
            onLog(
                "switch: held space \(id.raw) from "
                    + "'\(origin.screenName)'"
                    + (id == origin.name ? "" : " (was \(origin.name.raw))")
            )
        }
        focus.restore(into: &state.workspaces)
        placeHeldBatchLast(names)
    }

    /// A held id is never a declared one: every apply door calls
    /// this FIRST with the set it makes authoritative, and a held
    /// Space whose number that set claims moves to the next free
    /// number — unless it is about to go home under that very name.
    /// The walk and the batch follow the bar, never the dictionary
    /// (#1664); a Space the set does not claim keeps its number.
    func reclaimHeldNames(
        declared: Set<SpaceID>,
        into arrangement: HeldOrigin.Arrangement
    ) {
        let live = state.workspaces.allSpaces.map(\.id)
        let held = heldInBarOrder.filter { id in
            guard let origin = state.heldSpaces[id] else { return false }
            return !goesHomeInPlace(
                id,
                origin,
                declared: declared,
                into: arrangement
            )
        }
        var taken = declared.union(state.heldSpaces.keys).union(live)
            .union(expectingSpaces)
            .union(state.owedShortcutDrops)
        let names = held.map { id -> SpaceID in
            guard declared.contains(id) else { return id }
            let fresh = SpaceID.nextNumber(past: taken)
            taken.insert(fresh)
            return fresh
        }
        guard names != held else { return }
        var focus = heldFocusTrackers()
        for (id, fresh) in zip(held, names) where fresh != id {
            guard let origin = state.heldSpaces[id] else { continue }
            focus.spaceFocus[fresh] = focus.spaceFocus[id]
            moveMembers(of: id, to: fresh, under: origin.arrangement)
            state.heldSpaces[id] = nil
            state.heldSpaces[fresh] = origin
            onLog(
                "held space \(id.raw) renumbered \(fresh.raw): "
                    + "the arrangement declares \(id.raw)"
            )
        }
        focus.restore(into: &state.workspaces)
        placeHeldBatchLast(names)
    }

    /// Sends home every held Space `returnsHome` allows: everything
    /// inside goes into its origin Space and the held one retires.
    /// One whose screen is back but that does not return stays
    /// held, pinned home. Returns the Spaces that went home under
    /// their own name, whose mode the caller now owes.
    @discardableResult
    func refileHeldSpaces(
        declared: Set<SpaceID>,
        into arrangement: HeldOrigin.Arrangement
    ) -> [SpaceID] {
        var inPlace: [SpaceID] = []
        var focus = heldFocusTrackers()
        // Two can come home to one Space, the later row behind.
        for id in heldInBarOrder {
            guard let origin = state.heldSpaces[id],
                isConnected(screenKey: origin.screen)
            else { continue }
            guard
                returnsHome(origin, declared: declared, into: arrangement)
            else {
                spacePins[id] = origin.screen
                continue
            }
            state.heldSpaces[id] = nil
            // A temporary one is back as one, on its own screen,
            // under the number it holds (#1790).
            if origin.isTemporary {
                spacePins[id] = origin.screen
                state.temporaryArmed.insert(id)
                onLog(
                    "monitor change: temporary space \(id.raw) back "
                        + "on '\(origin.screenName)'"
                )
                continue
            }
            if goesHomeInPlace(
                id,
                origin,
                declared: declared,
                into: arrangement
            ) {
                inPlace.append(id)
            } else {
                // Every window remembered there, up or not — a
                // hidden app's, a restored filing — or its arrival
                // re-creates the retired id (#1646, #128).
                let remembered = state.rememberedSpaces
                    .filter { $0.value.space == id }.keys
                    .sorted { $0.raw < $1.raw }
                for window in remembered {
                    state.refileAway(of: window, to: origin.name)
                }
                oweShortcutDrop(id)  // its hold ended (#1827)
                // Either Space's windows may lose their tiling here;
                // the resolve re-anchors these slots to the screen.
                let tiles =
                    state.tilingToggles[id]
                    ?? state.tilingStart.startsTiled(origin.name)
                if !tiles { seedSlotsBeforeTilingOff([id, origin.name]) }
                // Ahead of the drop, which forgets the id (#3821).
                carryStores(
                    of: id,
                    to: origin.name,
                    under: origin.arrangement
                )
                let row = rowComingHome(from: id, to: origin.name)
                forwardWindows(of: id, to: origin.name)
                if let row { layRow(row, in: origin.name) }
                // The number's own focus stands where it has one.
                focus.spaceFocus[origin.name] =
                    focus.spaceFocus[origin.name] ?? focus.spaceFocus[id]
                tiler.settings.removeSpace(id)
            }
            onLog(
                "monitor change: returned held space \(id.raw) to "
                    + "\(origin.name.raw) on '\(origin.screenName)'"
            )
        }
        focus.restore(into: &state.workspaces)
        return inPlace
    }

    /// Boot's way into a hold (#1646): holds each Space a session
    /// snapshot recorded as held, under the id
    /// `restoreHeldSpaces` gave it, ahead of the replay that files
    /// its windows — creating it where it is missing, the one
    /// Space a restore creates (#633), since no config declares
    /// it. Only a created Space joins the bar's held batch; one
    /// that exists is the declared Space it goes home into.
    func restoreHolds(_ holds: [(id: SpaceID, origin: HeldOrigin)]) {
        var created: [SpaceID] = []
        for (id, origin) in holds {
            if state.workspaces[id] == nil {
                state.workspaces.ensureSpace(id)
                created.append(id)
            }
            state.heldSpaces[id] = origin
            onLog(
                "restart: held space \(id.raw) from "
                    + "'\(origin.screenName)'"
                    + (id == origin.name ? "" : " (was \(origin.name.raw))")
            )
        }
        placeHeldBatchLast(created)
    }

    /// Ends a hold whose number goes with it (`delete_space`, the
    /// emptied retire), owing its shortcuts (#1827).
    func endHold(of id: SpaceID) {
        oweShortcutDrop(id)
        state.heldSpaces[id] = nil
    }

    /// Retires every held Space nothing is in any more — no live
    /// member, no away member, no window remembered there that
    /// will come back (a hidden app's; a closed one will not) —
    /// #1507 ruling 4. Returns whether any retired.
    @discardableResult
    func retireEmptiedHeldSpaces() -> Bool {
        var retired = false
        for id in state.heldSpaces.keys {
            let space = state.workspaces[id]
            guard spaceHoldsNothing(id) else { continue }
            guard space != nil,
                let other = state.workspaces.allSpaces.first(where: {
                    $0.id != id
                })?.id
            else {
                endHold(of: id)
                continue
            }
            tiler.settings.removeSpace(id)
            // Still held, so its sizes' owner is its origin (#2921).
            forwardWindows(of: id, to: other)
            endHold(of: id)
            retired = true
        }
        return retired
    }

    /// The Spaces the live arrangement's holds go home into, renamed.
    func renameHeldHomes(_ names: [SpaceID: SpaceID]) {
        state.heldSpaces = state.heldSpaces.mapValues {
            $0.arrangement == liveArrangement ? $0.renamed(names) : $0
        }
    }

    /// Ends every held Space's record, the Space untouched (a reset).
    func forgetHeldSpaces() {
        state.heldSpaces = [:]
    }

    /// Moves a Space's members, live and remembered, into a new one,
    /// in its own mode and arrangement; its sizes stay `owner`'s
    /// (#2921). A held Space's renumber and a rename share it.
    func moveMembers(
        of source: SpaceID,
        to target: SpaceID,
        under owner: HeldOrigin.Arrangement?
    ) {
        let row = state.workspaces[source]
        let mode = row?.mode ?? .bsp
        state.workspaces.ensureSpace(target, mode: mode)
        for window in state.workspaces[source]?.windows ?? [] {
            state.workspaces.add(window, to: target)
            reanchorFloat(window, to: target)
            // Its frame is the other Space's layout's (#1177).
            refiledWindows.insert(window)
        }
        // Each add dropped its window's break and shares (#4338);
        // `restore` reads no session sizes, so none are looked up.
        if let row {
            layRow(SpaceArrangement(row, sessionSizes: .none), in: target)
        }
        // Every remembered window, a hidden app's included (#1669).
        state.renameRememberedSpace(source, to: target)
        carryStores(of: source, to: target, under: owner)
        // Its steps name the old id; they cannot validate (#3515).
        layoutHistory.history.clear(source)
        heldScreenCalls = heldScreenCalls.map {  // #3631
            guard case .pin(source, let arg) = $0 else { return $0 }
            return .pin(target, arg)
        }
    }

    /// Hands `target` every session store of `source`, for a
    /// renumber and a go-home alike. Sizes, toggles and flips replace
    /// the target's, absence included (#4137); visits and remembered
    /// focus merge; a Monocle hold replaces where there is one.
    private func carryStores(
        of source: SpaceID,
        to target: SpaceID,
        under owner: HeldOrigin.Arrangement?
    ) {
        spaceHistory.trails.rekey(source, to: target)  // #1655
        spaceHistory.lastSwitch.rekey(source, to: target)  // #3821
        rekeyTilingToggles(source, to: target)  // #3008
        tiler.rekeyMonocleShown(space: source, to: target)  // #4001
        rekeyHonoredFocus(space: source, to: target)  // #4001
        rekeyStackFlips(source, to: target)  // #2771
        rekeySessionRatios(source, to: target, under: owner)
        rekeySizeChecks(source, to: target, under: owner)
        lineups.rekeyTemporaryCells(source, to: target)  // #4234
    }
}
