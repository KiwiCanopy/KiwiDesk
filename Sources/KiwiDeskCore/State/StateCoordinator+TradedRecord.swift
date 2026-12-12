import Foundation

/// A departure re-filed under an explicit Desktop-move target
/// (#1150), and the record trade a KiwiHub swap rides on it
/// (#2884, design-decisions ▸ Swap here).
extension StateCoordinator {
    /// Re-files the departure the destroy fold just recorded under
    /// `space`, in the fold's own synchronous arm, before any
    /// reader. The slot record is retired, its rank meaning nothing
    /// outside the Space it was taken in — unless `trade` exchanges
    /// it: the window's record passes to the partner, still away
    /// and remembered in the Space the window left, and the window
    /// takes the traded one. False, and a no-op, for anything but
    /// a `.departed` record.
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
    /// holder; it ends traded, put back, or through
    /// `retireTakenRecord`.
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

    /// Ends a taken record no departure paid, as
    /// `retireDepartureRecord` ends one in place.
    mutating func retireTakenRecord(_ slot: DepartedSlot?) {
        guard let holder = slot?.handedTo else { return }
        promoteHandedBreak(heldBy: holder)
    }
}
