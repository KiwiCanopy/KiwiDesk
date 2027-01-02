import Foundation

/// The rows a departing window leaves, each checked for hand-set
/// sizes that divide nothing any more (#4236).
extension KiwiCore {
    /// `window` is gone for good from `space`, on `desktop` where one
    /// is known, and from the row it was put in the pocket from:
    /// checks every row that counted it. An arrangement that is not
    /// live is checked when it is next applied.
    func endSizesLeft(
        by window: WindowID,
        from space: SpaceID?,
        on desktop: SkyLight.SpaceID? = nil,
        pocketedFrom place: RowPlace? = nil
    ) {
        paySizesLeft(by: window, seenOn: nil)
        if let space { endEmptySizes(sizeCheck(of: space, on: desktop)) }
        if let place { endEmptySizes(leaving: place) }
        let host = desktop ?? space.flatMap(sizesDesktop(of:))
        for (owner, held) in arrangementsRemembering(window)
        where owner != liveArrangement {
            desktopMemory.owedSizeChecks.insert(
                SizeCheck(owner: owner, space: held, desktop: host)
            )
        }
    }

    /// Ends the empty sizes of the row a pocket window left, once it
    /// counts there no more.
    func endEmptySizes(leaving place: RowPlace) {
        endEmptySizes(
            SizeCheck(
                owner: place.arrangement,
                space: place.space,
                desktop: place.desktop
            )
        )
    }

    /// Empties the slot of a pocket window that is gone or untied,
    /// and checks the row it was put in the pocket from.
    func emptyPocketSlot(_ slot: PocketSlot) {
        state.emptyPocket(slot.window)
        if let place = slot.place { endEmptySizes(leaving: place) }
    }

    // MARK: - A window moved to another Desktop

    /// Notes the row `window` leaves for the Desktop `target`: it
    /// counts there until a reading shows it elsewhere.
    func noteSizesLeft(
        by window: WindowID,
        from space: SpaceID?,
        on desktop: SkyLight.SpaceID?,
        to target: SkyLight.SpaceID
    ) {
        guard let space, let desktop, desktop != target else { return }
        desktopMemory.sizesLeft[window] = sizeCheck(of: space, on: desktop)
    }

    /// Checks the row `window` left once `host` is another Desktop,
    /// or at once where it is gone (nil). A move that never landed
    /// leaves the window counted where it still is.
    func paySizesLeft(by window: WindowID, seenOn host: SkyLight.SpaceID?) {
        guard let left = desktopMemory.sizesLeft[window],
            left.desktop != host
        else { return }
        desktopMemory.sizesLeft[window] = nil
        endEmptySizes(left)
    }

    /// `window` came back onto `desktop`, which settles its move: on
    /// the Desktop it left, nothing was left.
    func settleSizesLeft(
        by window: WindowID,
        arrivedOn desktop: SkyLight.SpaceID
    ) {
        paySizesLeft(by: window, seenOn: desktop)
        desktopMemory.sizesLeft[window] = nil
    }

    // MARK: - A window back from the Dock

    /// Checks the row `window` was minimized from, unless it is back
    /// in it: another Space or Desktop's row has it now.
    func settleMinimizedRow(
        _ row: AppliedEffects.MinimizedRow,
        of window: WindowID
    ) {
        let space = state.workspaces.space(of: window)
        let desktop = space.flatMap(sizesDesktop(of:))
        guard
            space != row.space
                || (row.desktop != nil && desktop != nil
                    && desktop != row.desktop)
        else { return }
        endEmptySizes(sizeCheck(of: row.space, on: row.desktop))
    }

    /// Ends the place of each window closed while in the Dock, ahead
    /// of a fold that changes a row: that close sends no event, so
    /// the row would count the window until its app quits. A window
    /// in the Dock reads hosted (`retireGoneRestoredFilings`), and an
    /// unanswered read judges nothing.
    func endClosedMinimizedPlaces(before event: KiwiEvent) {
        let arriving: WindowID?
        switch event {
        case .windowCreated(let window): arriving = window.id
        case .windowDestroyed, .windowHidden: arriving = nil
        default: return
        }
        let closed = state.rememberedSpaces.keys.filter {
            $0 != arriving && state.windows[$0] == nil
                && state.minimizedFrom($0) != nil
                && desktopMemory.readWindowSpace($0) == .gone
        }
        for id in closed.sorted(by: { $0.raw < $1.raw }) {
            let space = state.minimizedFrom(id)
            let desktop = state.departedOwners[id]?.desktop
            state.forgetRestoredFiling(of: id)
            endSizesLeft(by: id, from: space, on: desktop)
            onLog("minimized: w\(id.raw) closed in the Dock")
        }
    }

    // MARK: - The stores' lifecycle

    /// A renumbered or held Space keeps its checks under `owner`, as
    /// `rekeySessionRatios` keeps its sizes, and the places its
    /// pocket windows left.
    func rekeySizeChecks(
        _ old: SpaceID,
        to new: SpaceID,
        under owner: HeldOrigin.Arrangement?
    ) {
        desktopMemory.mapSizeChecks {
            guard $0.space == old, $0.owner == owner else { return $0 }
            return SizeCheck(owner: owner, space: new, desktop: $0.desktop)
        }
        state.mapRowPlaces {
            guard $0.space == old, $0.arrangement == owner
            else { return $0 }
            var place = $0
            place.space = new
            return place
        }
    }

    /// A renamed profile keeps its checks, and its rows the pocket
    /// windows put in from them.
    func rekeySizeChecks(profile old: String, to new: String) {
        state.mapRowPlaces {
            guard $0.arrangement == .profile(old) else { return $0 }
            var place = $0
            place.arrangement = .profile(new)
            return place
        }
        desktopMemory.mapSizeChecks {
            guard $0.owner == .profile(old) else { return $0 }
            return SizeCheck(
                owner: .profile(new),
                space: $0.space,
                desktop: $0.desktop
            )
        }
    }

    /// A Space whose hold ended keeps its sizes, its checks and the
    /// places its pocket windows left, now `new`'s (#4612). What `new`
    /// still had under that id was an earlier Space's.
    func handSizes(
        of space: SpaceID,
        from old: HeldOrigin.Arrangement,
        to new: HeldOrigin.Arrangement
    ) {
        // The live profile's own file can be the one that is gone.
        guard old != new else { return }
        forgetSizes(of: space, under: new)
        var moved: [SessionSizingKey: SessionRatios] = [:]
        for (key, ratios) in sessionSizing(of: space).entries
        where key.arrangement == old {
            moved[.init(desktop: key.desktop, arrangement: new)] = ratios
        }
        forgetSessionRatios(of: space, under: old)
        adoptSessionRatios(moved, oneEntry: nil, of: space)
        desktopMemory.mapSizeChecks {
            guard $0.space == space, $0.owner == old else { return $0 }
            return SizeCheck(owner: new, space: space, desktop: $0.desktop)
        }
        state.mapRowPlaces {
            guard $0.space == space, $0.arrangement == old
            else { return $0 }
            var place = $0
            place.arrangement = new
            return place
        }
    }

    /// A dropped Space ends its checks where it ends its sizes
    /// (`forgetDroppedSessionRatios`).
    func forgetSizeChecks(of space: SpaceID) {
        guard desktopMemory.installing?.switching != true else { return }
        forgetSizeChecks(of: space, under: sizingOwner(of: space))
    }

    /// Ends every size and place left in `space` under `owner`, for a
    /// Space that does not come back with it (#4530).
    func forgetSizes(
        of space: SpaceID,
        under owner: HeldOrigin.Arrangement?
    ) {
        forgetSessionRatios(of: space, under: owner)
        forgetSizeChecks(of: space, under: owner)
    }

    /// Forgets `space`'s sizes on every Desktop under `owner` alone.
    func forgetSessionRatios(
        of space: SpaceID,
        under owner: HeldOrigin.Arrangement?
    ) {
        mapSessionRatios { arrangement, id, ratios in
            if id == space, arrangement == owner { ratios = SessionRatios() }
        }
    }

    private func forgetSizeChecks(
        of space: SpaceID,
        under owner: HeldOrigin.Arrangement?
    ) {
        desktopMemory.mapSizeChecks {
            $0.space == space && $0.owner == owner ? nil : $0
        }
        state.mapRowPlaces {
            $0.space == space && $0.arrangement == owner ? nil : $0
        }
    }

    /// A dropped Space ends the places minimized windows left in it.
    /// A profile switch's prune keeps them: the Space comes back with
    /// its arrangement.
    func forgetMinimizedPlaces(of space: SpaceID) {
        guard desktopMemory.installing?.switching != true else { return }
        state.forgetMinimizedPlaces(in: space)
    }

    /// A deleted or rebuilt arrangement leaves no check behind.
    func forgetSizeChecks(under owner: HeldOrigin.Arrangement) {
        desktopMemory.mapSizeChecks { $0.owner == owner ? nil : $0 }
        state.mapRowPlaces { $0.arrangement == owner ? nil : $0 }
    }
}
