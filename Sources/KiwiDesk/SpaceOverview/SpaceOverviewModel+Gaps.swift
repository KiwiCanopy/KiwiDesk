import CoreGraphics
import KiwiDeskCore

/// The gaps themselves (#4528): a Space laid out as after the drop,
/// and the windows on their way between the hand and there.
extension SpaceOverviewModel {
    /// Lays the landing's Space out as after the drop, once. `stood`
    /// has the windows that had their gaps there before a reading.
    func openRoom(from stood: [WindowID: StoodRect] = [:]) {
        guard let lift, lift.room == nil, let landing = lift.answer.landing
        else { return }
        if case .swap = landing {
            self.lift?.swap = landing
            return settle(landing, placed: [], emptiesHand: true)
        }
        let placed = makeRoom(
            for: lift.items.map(\.window),
            at: landing,
            from: lift.hand.merging(stood) { $1 }
        )
        settle(
            landing,
            placed: placed,
            emptiesHand: placed.count == lift.items.count
        )
    }

    /// Shows the landing's Space after the drop of `held` and lets
    /// each start from its rect of `from`; those that stand in a gap.
    /// None where no window would: without tiling, and in a layout
    /// that leaves them behind its "+n".
    func makeRoom(
        for held: [SpaceOverviewSpace.Window],
        at landing: SpaceOverviewLanding,
        from: [WindowID: StoodRect]
    ) -> Set<WindowID> {
        guard let (column, index) = place(ofSpace: landing.space)
        else { return [] }
        let space = column.spaces[index]
        let desk = doors.preview(
            held.map(\.id),
            landing.slot,
            landing.space,
            space.focus
        )
        guard let desk else { return [] }
        let placed = Set(
            desk.windows.filter { $0.place != .behind }.map(\.id)
        ).intersection(held.map(\.id))
        guard !placed.isEmpty else { return [] }
        space.preview(desk, arriving: held, about: landing.target)
        for id in placed {
            put(id, from[id], in: index, of: column)
        }
        return placed
    }

    /// Draws `id` at `from`, on its way to its frame.
    func put(
        _ id: WindowID,
        _ from: StoodRect?,
        in index: Int,
        of column: SpaceOverviewColumn
    ) {
        let space = column.spaces[index]
        guard !still, let from else {
            space.drawn[id] = space.window(id)?.frame
            return
        }
        space.drawn[id] = desk(from.rect, in: index, of: column)
        if from.isFlying { space.flying.insert(id) }
    }

    private func settle(
        _ landing: SpaceOverviewLanding,
        placed: Set<WindowID>,
        emptiesHand: Bool
    ) {
        lift?.away = 0
        lift?.room = .init(
            landing: landing,
            placed: placed,
            emptiesHand: emptiesHand
        )
        if emptiesHand {
            lift?.settled.go(to: 1, over: 0.15)
        } else if lift?.settled.x != 0 {
            lift?.settled.go(to: 0, over: 0.1)
        }
        onChange()
    }

    /// The windows go back into the hand from where they stood.
    func closeRoom() {
        guard let lift, let room = lift.room else { return }
        let from = lift.leaving(placedRects())
        self.lift?.room = nil
        place(ofSpace: room.landing.space)
            .map { $0.column.spaces[$0.index].endPreview() }
        takeBack(from)
    }

    private func takeBack(_ stood: [WindowID: StoodRect]) {
        guard let lift else { return }
        self.lift?.rested = 0
        self.lift?.away = 0
        self.lift?.settled.go(to: 0, over: 0.1)
        for item in lift.items.indices {
            guard let from = stood[lift.items[item].id] else { continue }
            self.lift?.items[item].start = from.rect
            self.lift?.items[item].startAt = lift.at
            self.lift?.gather.jump(to: 0)
            self.lift?.gather.target = 1
        }
        onChange()
    }

    /// The desk was read while the hand holds windows: one that closed
    /// leaves it, and the same landing keeps its room and its wait.
    /// `stood` is where the windows stood in the gaps before.
    func reholdLift(from stood: [WindowID: StoodRect]) {
        guard let before = lift else { return }
        let items = before.items.compactMap {
            item -> SpaceOverviewLift.Item? in
            guard let (column, index) = place(of: item.id),
                let window = column.spaces[index].window(item.id)
            else { return nil }
            var item = item
            item.window = window
            item.from = column.spaces[index].id
            return item
        }
        guard let first = items.first?.id else {
            lift = nil
            // The hand may have scrolled a stack between two Spaces.
            for column in columns { column.center(column.middle) }
            return
        }
        lift?.items = items
        if !items.contains(where: { $0.id == before.grabbed }) {
            lift?.grabbed = first
        }
        lift?.room = nil
        lift?.over = nil
        lift?.answer = .init()
        retarget()
        if lift?.answer.landing == before.answer.landing {
            lift?.rested = before.rested
        }
        guard let room = before.room else { return }
        if lift?.answer.landing == room.landing {
            openRoom(from: stood)
        } else {
            takeBack(before.leaving(stood))
        }
    }

    /// Where a window in a gap is drawn, global AX.
    struct StoodRect: Equatable {
        let rect: CGRect
        let isFlying: Bool
    }

    /// The windows that stand in their gaps now.
    func placedRects() -> [WindowID: StoodRect] {
        guard let standing,
            let (column, index) = place(ofSpace: standing.space)
        else { return [:] }
        return standing.placed.reduce(into: [:]) {
            $0[$1] = stoodRect($1, in: index, of: column)
        }
    }

    func stoodRect(
        _ id: WindowID,
        in index: Int,
        of column: SpaceOverviewColumn
    ) -> StoodRect? {
        let space = column.spaces[index]
        return space.drawn[id].map {
            StoodRect(
                rect: global($0, in: index, of: column),
                isFlying: space.flying.contains(id)
            )
        }
    }
}
