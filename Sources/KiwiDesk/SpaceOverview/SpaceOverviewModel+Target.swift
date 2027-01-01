import KiwiDeskCore

/// Where the windows picked up in the Space overview would go (#4528).
extension SpaceOverviewModel {
    /// What Core said about the place ↩ would take the carry to.
    struct CarryTarget {
        let over: SpaceOverviewLanding
        let ids: [WindowID]
        let answer: SpaceOverviewLift.Answer
        /// The window ⌥↩ would trade with, or why it would not.
        var swap: WindowID?
        var swapBlock: JumpSwapBlock?
    }

    /// Behind the selected window, or into an empty Space; nil on a
    /// window picked up itself.
    private var carryOver: SpaceOverviewLanding? {
        guard isCarrying, query.isEmpty || !matches.isEmpty, let selection
        else { return nil }
        guard let id = selection.window else {
            return .space(selection.space)
        }
        return carry.contains(id) ? nil : .beside(id, .after, selection.space)
    }

    /// Asked once for a place: the line reads it at every draw.
    var carryTarget: CarryTarget? {
        guard let over = carryOver else { return nil }
        if let carryAsked, carryAsked.over == over,
            carryAsked.ids == carry.ids
        {
            return carryAsked
        }
        var target = CarryTarget(
            over: over,
            ids: carry.ids,
            answer: answer(over, for: carry.ids)
        )
        if carry.ids.count == 1, let other = over.target {
            target.swapBlock = doors.swapRefusal(carry.ids[0], other)
            if target.swapBlock == nil { target.swap = other }
        }
        carryAsked = target
        return target
    }

    /// What a drop does there.
    var carryAnswer: SpaceOverviewLift.Answer {
        carryTarget?.answer ?? .init()
    }

    /// The selected window, where ⌥↩ would trade with it.
    var carrySwap: WindowID? { carryTarget?.swap }

    /// Selects `id` for an act on it. Selected already, it keeps the
    /// room made there.
    func aim(
        at id: WindowID,
        in index: Int,
        of column: SpaceOverviewColumn
    ) {
        guard !isSelected(id, column.spaces[index].id) else { return }
        select(id, in: index, of: column)
    }

    private func isSelected(_ id: WindowID?, _ space: SpaceID) -> Bool {
        selection?.window == id && selection?.space == space
    }

    /// A click where the carry would land, or stands already, drops it
    /// there; whether it was one.
    func dropsCarry(_ space: SpaceOverviewSpace, _ id: WindowID?) -> Bool {
        guard carry.isActive,
            isSelected(id, space.id)
                || id.map({ isPlaced($0, in: space) }) == true
        else { return false }
        dropCarry()
        return true
    }

    /// After a reading: the same place keeps its room and its wait, and
    /// one that had no room to show may have it now.
    /// `stood` is where the windows stood in their gaps.
    func reholdCarry(
        _ before: SpaceOverviewLanding?,
        from stood: [WindowID: StoodRect]
    ) {
        carry.keep { place(of: $0) != nil }
        carryAsked = nil
        guard carryAnswer.landing == before else { return carryRested = 0 }
        if carryRested >= Self.carryWait { openCarryRoom(from: stood) }
    }
}
