import Foundation

/// Which windows a Space's hand-set sizes still divide (#4236).
extension StateCoordinator {
    /// Whether `id` ever had a share of its row: tiled, full screen,
    /// or floated by the user or the pocket. A window floated by a
    /// rule or by detection, and an overlay, never had one.
    func holdsShare(_ id: WindowID) -> Bool {
        guard let window = windows[id], !window.isTransientOverlay
        else { return false }
        return !window.isFloating || userFloated.contains(id)
            || pocketSlot(of: id)?.place != nil
    }

    /// The windows away from `space` that come back to it, by the
    /// place they left. Where `desktop` is known, one the
    /// WindowServer hosts on another Desktop is not among them, so a
    /// window moved there stops counting once a reading shows it.
    func heldAway(
        from space: SpaceID,
        on desktop: SkyLight.SpaceID?
    ) -> [WindowID] {
        let pocketed = pocket.filter {
            $0.place?.space == space && $0.place?.rank != nil
                && hosted($0.window, on: desktop)
        }.map(\.window)
        let departed = departedSlots.filter { id, slot in
            guard windows[id] == nil, !closedDepartures.contains(id),
                !pocketed.contains(id),
                let memory = rememberedSpaces[id], memory.space == space
            else { return false }
            if case .restored = memory {
                guard !unjudgedFilings.contains(id) else { return false }
            } else if slot.shareless {
                return false
            }
            return hosted(id, on: desktop)
        }.keys
        return (departed + pocketed).sorted {
            (heldRank(of: $0) ?? .max, $0.raw)
                < (heldRank(of: $1) ?? .max, $1.raw)
        }
    }

    private func hosted(
        _ id: WindowID,
        on desktop: SkyLight.SpaceID?
    ) -> Bool {
        guard let desktop, let host = awayWindows[id]?.nativeSpace
        else { return true }
        return host == desktop
    }

    private func heldRank(of id: WindowID) -> Int? {
        pocketSlot(of: id)?.place?.rank ?? departedSlots[id]?.rank
    }

    /// The row `arrangement`'s sizes divide: its members that hold a
    /// share and the `away` windows at the place they left.
    func heldRow(
        of arrangement: SpaceArrangement,
        away: [WindowID]
    ) -> HeldRow {
        var row = arrangement.windows
        var breaks = arrangement.trackBreaks
        var ranks = departedRanks
        for id in away { ranks[id] = heldRank(of: id) }
        for id in away where !row.contains(id) {
            guard let rank = heldRank(of: id) else { continue }
            row.insert(
                id,
                at: Space.rankedInsertionIndex(
                    rank: rank,
                    in: row,
                    ranks: ranks
                )
            )
            if let place = pocketSlot(of: id)?.place, place.rank != nil {
                if place.heads { breaks.insert(id) }
                continue
            }
            guard let slot = departedSlots[id], slot.trackBreak == .head
            else { continue }
            breaks.insert(id)
            // Its holder heads the column only until it is back.
            if let holder = slot.handedTo,
                arrangement.handedBreaks.contains(holder)
            {
                breaks.remove(holder)
            }
        }
        return HeldRow(
            windows: row.filter { windows[$0] == nil || holdsShare($0) },
            trackBreaks: breaks
        )
    }
}
