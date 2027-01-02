import Foundation

/// Which windows a Space's hand-set sizes still divide (#4236).
extension StateCoordinator {
    /// Whether `id` ever had a share of `space`'s row: tiled, full
    /// screen, or floated by the user, or by the pocket while it has
    /// not left this Space yet. A window floated by a rule or by
    /// detection, and an overlay, never had one.
    func holdsShare(_ id: WindowID, in space: SpaceID) -> Bool {
        guard let window = windows[id], !window.isTransientOverlay
        else { return false }
        return !window.isFloating || userFloated.contains(id)
            || pocketSlot(of: id)?.place.map {
                $0.space == space && $0.rank == nil
            } == true
    }

    /// The windows away from `space` under `owner` that come back to
    /// it, by the place they left, one with no recorded place last.
    /// Where `desktop` is known, one that left on another Desktop is
    /// not among them, so a window moved there stops counting once a
    /// reading shows it; `fullScreens` are the full-screen Spaces, which
    /// name no Desktop.
    func heldAway(
        from space: SpaceID,
        under owner: HeldOrigin.Arrangement?,
        on desktop: SkyLight.SpaceID?,
        fullScreens: Set<SkyLight.SpaceID> = []
    ) -> [WindowID] {
        func counts(_ host: SkyLight.SpaceID?) -> Bool {
            guard let desktop, let host else { return true }
            return host == desktop || fullScreens.contains(host)
        }
        let pocketed = pocket.filter {
            $0.place?.space == space && $0.place?.arrangement == owner
                && $0.place?.rank != nil
        }
        let known = Set(pocketed.map(\.window))
        let departed = rememberedSpaces.filter { id, memory in
            guard memory.space == space, windows[id] == nil,
                !closedDepartures.contains(id), !known.contains(id)
            else { return false }
            switch memory {
            case .departed: break
            case .restored, .minimized:
                if unjudgedFilings.contains(id) { return false }
            }
            if departedSlots[id]?.shareless == true { return false }
            return counts(
                awayWindows[id]?.nativeSpace ?? departedOwners[id]?.desktop
            )
        }.keys
        return
            (departed
            + pocketed.filter { counts($0.place?.desktop) }.map(\.window))
            .sorted {
                (heldRank(of: $0) ?? .max, $0.raw)
                    < (heldRank(of: $1) ?? .max, $1.raw)
            }
    }

    private func heldRank(of id: WindowID) -> Int? {
        pocketSlot(of: id)?.place?.rank ?? departedSlots[id]?.rank
    }

    /// The row `arrangement`'s sizes divide in `space`: its members
    /// that hold a share and the `away` windows at the place they left.
    func heldRow(
        of arrangement: SpaceArrangement,
        in space: SpaceID,
        away: [WindowID]
    ) -> HeldRow {
        // One out of the pocket floats at the row's end, and counts
        // where it left.
        var row = arrangement.windows.filter {
            !(away.contains($0) && pocketSlot(of: $0)?.place?.rank != nil)
        }
        var breaks = arrangement.trackBreaks
        var columns = arrangement.sharedColumns
        var ranks = departedRanks
        for id in away { ranks[id] = heldRank(of: id) }
        for id in away where !row.contains(id) {
            guard let rank = heldRank(of: id) else {
                row.append(id)
                continue
            }
            // Only marked, a pocket window left its row another way.
            let noted = pocketSlot(of: id)?.place
            let place = noted?.rank == nil ? nil : noted
            let slot = place == nil ? departedSlots[id] : nil
            let column = place?.column ?? slot?.column
            row.insert(
                id,
                at: Space.rankedSlot(
                    rank: rank,
                    in: row,
                    ranks: ranks,
                    column: column,
                    labels: columns
                )
            )
            columns[id] = column
            guard (place?.trackBreak ?? slot?.trackBreak) == .head
            else { continue }
            breaks.insert(id)
            // Its holder heads the column only until it is back.
            if let holder = place?.handedTo ?? slot?.handedTo,
                arrangement.handedBreaks.contains(holder)
            {
                breaks.remove(holder)
            }
        }
        return HeldRow(
            windows: row.filter {
                windows[$0] == nil || away.contains($0)
                    || holdsShare($0, in: space)
            },
            trackBreaks: breaks,
            sharedColumns: columns
        )
    }
}
