import Foundation

/// The place a pocket window left in its row, and its way back
/// (#4236): the rank and the hand-off a hidden window's record keeps,
/// filed in the slot because the window stays tracked.
extension StateCoordinator {
    /// Records where `id` stood as it first leaves its row for the
    /// pocket, and answers that place; a later put-back leaves from
    /// no layout.
    mutating func notePocketPlace(of id: WindowID) -> RowPlace? {
        guard let index = pocketIndex(of: id),
            let place = pocket[index].place, place.rank == nil,
            workspaces.space(of: id) == place.space
        else { return nil }
        rememberDepartedSlot(of: id, in: place.space)
        guard let slot = departedSlots[id] else { return nil }
        let left = RowPlace(
            space: place.space,
            arrangement: place.arrangement,
            desktop: place.desktop,
            rank: slot.rank,
            trackBreak: slot.trackBreak,
            handedTo: slot.handedTo,
            share: slot.share,
            column: slot.column
        )
        pocket[index].place = left
        // The place keeps the link, so the record promotes nobody.
        departedSlots[id]?.handedTo = nil
        retireDepartureRecord(of: id)
        return left
    }

    /// Marks the column `place` handed on as lent, so its window
    /// takes it back.
    mutating func markColumnHandedOver(of place: RowPlace) {
        guard let holder = place.handedTo else { return }
        workspaces.withSpace(place.space) {
            $0.markHandedBreak(of: holder)
        }
    }

    /// Drops every link that names `holder`: it holds no lent column.
    mutating func forgetLoans(to holder: WindowID) {
        let heads = departedSlots.filter { $0.value.handedTo == holder }.keys
        for id in heads { departedSlots[id]?.handedTo = nil }
        for index in pocket.indices
        where pocket[index].place?.handedTo == holder {
            pocket[index].place?.handedTo = nil
        }
    }

    /// The pocket as an in-place restart carries it: a link whose
    /// column is no longer lent goes, or the replay would lend the
    /// holder's own. A holder in the pocket has the loan in its place.
    func pocketForRestart() -> [PocketSlot] {
        pocket.map { slot in
            guard let place = slot.place, let holder = place.handedTo,
                workspaces[place.space]?.handedBreaks.contains(holder)
                    != true,
                pocketSlot(of: holder)?.place?.trackBreak != .handed
            else { return slot }
            var out = slot
            out.place?.handedTo = nil
            return out
        }
    }

    /// The window of `place` comes back to it no more: the member
    /// that took its column keeps it (#1387).
    mutating func giveUpColumn(of place: RowPlace) {
        guard let holder = place.handedTo else { return }
        handColumnOver(to: holder, share: place.share)
    }

    /// Rewrites the row each pocket window left; nil drops it, and
    /// the window counts nowhere. The one door a Space's or an
    /// arrangement's lifecycle takes.
    mutating func mapRowPlaces(_ body: (RowPlace) -> RowPlace?) {
        for index in pocket.indices {
            guard let place = pocket[index].place else { continue }
            pocket[index].place = body(place)
            if pocket[index].place == nil { giveUpColumn(of: place) }
        }
    }

    /// Takes the place out of `id`'s slot ahead of an unmark, which
    /// returns the window to it or gives it up.
    mutating func takeRowPlace(of id: WindowID) -> RowPlace? {
        guard let index = pocketIndex(of: id) else { return nil }
        defer { pocket[index].place = nil }
        return pocket[index].place
    }

    /// Puts `id`, filed back into the Space of `place`, where it
    /// stood in the row, by the rank rule every return takes (#1207),
    /// with its Track column and its sizes.
    mutating func returnToRow(_ place: RowPlace, of id: WindowID) {
        guard let rank = place.rank,
            workspaces.space(of: id) == place.space
        else { return }
        let ranks = departedRanks
        returnLentWidth(heldBy: id, in: place.space)
        workspaces.withSpace(place.space) {
            // A column lent to it while it was out stays behind.
            $0.handTrackBreakToSuccessor(of: id)
            $0.reseat(
                id,
                rank: rank,
                ranks: ranks,
                column: $0.mode == .scrolling ? place.column : nil
            )
            if $0.mode == .track, place.trackBreak == .head {
                $0.takeTrackBreakBack(for: id, from: place.handedTo)
            }
            if let share = place.share { $0.takeShareBack(share, for: id) }
        }
        departedSlots[id] = DepartedSlot(rank: rank)
    }
}
