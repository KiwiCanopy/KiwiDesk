import CoreGraphics
import KiwiDeskCore

/// Windows picked up by key or ⌘-click in the Space overview (#4528):
/// they stay where they are until a target has been selected a while,
/// then stand in their gaps there.
extension SpaceOverviewModel {
    /// Longer than the pointer's wait: collecting windows pauses on
    /// each.
    static let carryWait = 0.4

    /// Whether the keys drop what is carried.
    var isCarrying: Bool { carry.isActive && lift == nil }

    // MARK: picking up

    /// Picks up the selected window, or puts it back.
    func togglePick() {
        guard let id = selection?.window else { return onDeadKey() }
        togglePick(id)
    }

    /// Ends the search, which would hide the empty Spaces a drop can
    /// go to; the selection stays.
    func togglePick(_ id: WindowID) {
        guard !isOver, lift == nil, let (column, index) = place(of: id),
            let window = column.spaces[index].window(id)
        else { return onDeadKey() }
        if let block = window.info.block, !carry.contains(id) {
            return say(DesktopsText.refusal(.carryBlocked(window.info, block)))
        }
        endSearch()
        clearLine()
        select(id, in: index, of: column)
        carry.toggle(id)
        carryRested = 0
        if let words = SpaceOverviewText.spoken(self) { onAnnounce(words) }
        onChange()
    }

    private func endSearch() {
        query = ""
        matches = []
    }

    /// Words in the line until the next act.
    func say(_ words: String) {
        refusal = words
        onDeadKey()
        onAnnounce(words)
        onChange()
    }

    // MARK: acting

    /// Drops the carry at the selection; `follow` goes there too.
    func dropCarry(follow: Bool = false) {
        carryAsked = nil
        let answer = carryAnswer
        guard let landing = answer.landing else {
            return answer.refusal
                .map { say(DesktopsText.moveRefusal($0)) } ?? onDeadKey()
        }
        let ids = carry.ids
        let from = handRects(of: ids)
        let failures = doors.drop(ids, landing.slot, landing.space)
        endCarry()
        fly(from)
        let stayed = Set(failures.map(\.window))
        let moved = ids.first { !stayed.contains($0) }
        if let moved { self.follow(moved, into: landing.space) }
        if let failure = failures.first {
            refuse(failure.window, failure.reason)
        } else if follow {
            pick(lineup: nil)
        }
        onChange()
    }

    func swapCarry() {
        guard isCarrying else { return onDeadKey() }
        carryAsked = nil
        guard let target = carrySwap else {
            return carryTarget?.swapBlock
                .map { say(DesktopsText.swapRefusal($0)) } ?? onDeadKey()
        }
        let id = carry.ids[0]
        let from = handRects(of: [id, target])
        guard doors.swap(id, target) else { return refuse(id, nil) }
        let space = selection?.space
        endCarry()
        fly(from)
        if let space { follow(id, into: space) }
        onChange()
    }

    /// Where the windows are drawn now: in their gaps, else at home.
    private func handRects(of ids: [WindowID]) -> [WindowID: StoodRect] {
        ids.reduce(into: [:]) { rects, id in
            rects[id] = place(of: id).flatMap {
                stoodRect(id, in: $0.index, of: $0.column)
            }
        }
        .merging(placedRects()) { $1 }
    }

    private func endCarry() {
        closeCarryRoom()
        carry.cancel()
        endSearch()
        reload(quiet: true)
    }

    /// Puts all of them back.
    func cancelCarry() {
        closeCarryRoom()
        carry.cancel()
        if let words = SpaceOverviewText.spoken(self) { onAnnounce(words) }
        onChange()
    }

    // MARK: the room

    /// Counts the wait; whether it runs.
    func stepCarry(_ dt: Double) -> Bool {
        guard isCarrying, carryRoom == nil, carryRested < Self.carryWait
        else { return false }
        carryRested += dt
        guard carryRested >= Self.carryWait else { return true }
        openCarryRoom()
        return carryRoom != nil
    }

    func openCarryRoom(from stood: [WindowID: StoodRect] = [:]) {
        guard let landing = carryAnswer.landing else { return }
        var held: [SpaceOverviewSpace.Window] = []
        var from: [WindowID: StoodRect] = [:]
        for id in carry.ids {
            guard let (column, index) = place(of: id),
                let window = column.spaces[index].window(id)
            else { continue }
            held.append(window)
            from[id] = stoodRect(id, in: index, of: column).map {
                StoodRect(rect: $0.rect, isFlying: true)
            }
        }
        let placed = makeRoom(
            for: held,
            at: landing,
            from: from.merging(stood) { $1 }
        )
        guard !placed.isEmpty else { return }
        carryRoom = CarryRoom(landing: landing, placed: placed)
        onChange()
    }

    /// Windows of another Space stand in their places again at once:
    /// they never left them.
    func closeCarryRoom() {
        carryRested = 0
        guard let room = carryRoom else { return }
        carryRoom = nil
        place(ofSpace: room.landing.space)
            .map { $0.column.spaces[$0.index].endPreview() }
        onChange()
    }

    /// The Space that makes room for the carry, and the windows that
    /// stand in a gap there.
    struct CarryRoom: Equatable {
        let landing: SpaceOverviewLanding
        let placed: Set<WindowID>
    }

    /// The Space that makes room now, and who stands in it: the hand's
    /// room or the carry's, never both.
    var standing: (space: SpaceID, placed: Set<WindowID>)? {
        lift?.room.map { ($0.landing.space, $0.placed) }
            ?? carryRoom.map { ($0.landing.space, $0.placed) }
    }

    /// Whether `id` stands in the gap made for it in `space`.
    func isPlaced(_ id: WindowID, in space: SpaceOverviewSpace) -> Bool {
        guard let standing, standing.space == space.id else { return false }
        return standing.placed.contains(id)
    }

    /// Whether its place in `space` is empty: it is in the hand, or in
    /// a gap of another Space.
    func isAway(_ id: WindowID, from space: SpaceOverviewSpace) -> Bool {
        guard !isPlaced(id, in: space) else { return false }
        return lift?.ids.contains(id) == true
            || standing?.placed.contains(id) == true
    }

    /// The number a picked-up window wears: its turn in the drop, from
    /// two of them up.
    func pickNumber(of id: WindowID) -> Int? {
        guard carry.ids.count > 1 else { return nil }
        return carry.ids.firstIndex(of: id).map { $0 + 1 }
    }
}
