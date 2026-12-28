import Foundation

/// One focus a close lost, as it stood at that close. The window it
/// goes to is picked when the return runs, since a fold can close or
/// refocus more windows first (#4433).
struct CloseReturnDebt {
    let pid: pid_t?
    /// The Space a delayed close is owed its return in (#2002).
    let owedSpace: SpaceID?
    let ownSwitch: OwnSwitch?
    /// The windows ahead of the closed one in its row; nil for one
    /// that was not tiled.
    let ahead: [WindowID]?
    let closedAt: Date
    let mark: ContinuousClock.Instant
    /// The Space in front at the close.
    let front: SpaceID?

    /// The closed window's slot in `row` as it is now: a fold may have
    /// closed windows ahead of it since.
    func slot(in row: [WindowID]) -> Int? {
        ahead.map { Set($0).intersection(row).count }
    }
}

/// The one return a fold owes, however many of its closes lost the
/// focus: the last one's, save that a delayed close's goes first.
struct CloseReturnDebts {
    private(set) var owed: CloseReturnDebt?
    private(set) var plain: CloseReturnDebt?

    mutating func note(_ debt: CloseReturnDebt) {
        if debt.owedSpace == nil { plain = debt } else { owed = debt }
    }

    mutating func standDown() { plain = nil }
}

extension KiwiCore {
    /// Runs the return now, or once after the running fold's pass.
    func oweCloseReturn(_ facts: CloseReturnFacts) {
        let removed = facts.effects.removedWindow
        let row =
            facts.owedSpace.flatMap { state.workspaces[$0] }
            ?? activeSpace
        let ahead = removed?.tiledSlot.flatMap { slot in
            row.map { state.effectiveTiledMembers(of: $0).prefix(slot) }
        }
        let debt = CloseReturnDebt(
            pid: removed?.pid,
            owedSpace: facts.owedSpace,
            ownSwitch: facts.ownSwitch,
            ahead: ahead.map(Array.init),
            closedAt: wallClock(),
            mark: .now,
            front: state.workspaces.activeSpace
        )
        if resyncFold != nil {
            resyncFold?.closeReturns.note(debt)
        } else {
            var debts = CloseReturnDebts()
            debts.note(debt)
            payCloseReturns(debts)
        }
    }

    /// Pays at most one return: the plain one stands in where the owed
    /// one lapsed or has no window left to raise.
    func payCloseReturns(_ debts: CloseReturnDebts) {
        if let owed = debts.owed, !lapsed(owed), returnFocus(owed) { return }
        guard let plain = debts.plain, !returnFocus(plain) else { return }
        noteEmptiedSpace(closing: plain.pid, at: plain.closedAt)
    }

    /// Whether the focus moved on between the close and the fold's
    /// pass: a handler's act, which an owed switch would undo. A Space
    /// the pass itself retired is no such act.
    private func lapsed(_ debt: CloseReturnDebt) -> Bool {
        if eventLoop.focusCommanded(since: debt.mark) { return true }
        guard let front = debt.front,
            state.workspaces[front] != nil
        else { return false }
        return state.workspaces.activeSpace != front
    }
}
