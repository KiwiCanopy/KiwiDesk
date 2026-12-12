import Foundation
import Testing

@testable import KiwiDeskCore

/// A restart brings a Space's row back in its captured order for
/// the windows the replay does not find in place (#3879): one that
/// arrives after it (a locked session, a slow app, the heal) and
/// one carried as pending that the boot scan already tracks. On
/// the device (2026-12-13) the late row came back in arrival
/// order after the focused window, the carried one in scan order.
@Suite("A restart keeps the row order (#3879)")
@MainActor
struct RestartRowOrderTests {
    private let space = SpaceID(1)
    /// The device's captured order, unlike id order.
    private let row = [
        WindowID(900_712), WindowID(900_800),
        WindowID(900_868), WindowID(900_846),
    ]

    private func arrive(_ id: WindowID, in state: inout StateCoordinator) {
        state.apply(
            .windowCreated(
                ManagedWindow(id: id, pid: 900_001, appName: "A")
            )
        )
    }

    private func roundTrip(_ s: StateSnapshot) throws -> StateSnapshot {
        try JSONDecoder().decode(
            StateSnapshot.self,
            from: JSONEncoder().encode(s)
        )
    }

    private func freshDesk() -> StateCoordinator {
        var state = StateCoordinator()
        state.workspaces.ensureSpace(space)
        state.workspaces.ensureSpace(SpaceID(2))
        state.workspaces.activate(space)
        return state
    }

    /// The capture of a desk showing `row` in Space 1.
    private func shownCapture() throws -> StateSnapshot {
        var desk = freshDesk()
        for id in row { arrive(id, in: &desk) }
        desk.workspaces.withSpace(space) { $0.windows = row }
        let snapshot = try roundTrip(desk.snapshot())
        let record = snapshot.spaces.first { $0.id == "1" }
        #expect(record?.windows == row.map(\.raw))
        return snapshot
    }

    private func members(_ state: StateCoordinator) -> [WindowID] {
        state.workspaces[space]?.windows ?? []
    }

    @Test("a window arriving after the replay takes its slot")
    func lateArrivalTakesItsSlot() throws {
        var next = freshDesk()
        next.adopt(try shownCapture())
        // The device's order: the focused window first.
        for id in [row[3], row[1], row[2], row[0]] {
            arrive(id, in: &next)
        }
        #expect(members(next) == row)
    }

    /// A departure before the late arrival re-ranks the members in
    /// the row; it counts the restored filings as siblings, or the
    /// late window lands behind a member it led.
    @Test("a departure before the late arrival keeps its slot")
    func departureBeforeArrivalKeepsTheSlot() throws {
        var next = freshDesk()
        next.adopt(try shownCapture())
        for id in row.dropFirst() { arrive(id, in: &next) }
        next.rememberDepartedSlot(of: row[3], in: space)
        next.workspaces.remove(row[3])
        next.rememberedSpaces[row[3]] = .departed(space)
        arrive(row[0], in: &next)
        arrive(row[3], in: &next)
        #expect(members(next) == row)
    }

    @Test("a carried window the scan tracks takes its slot")
    func trackedPendingTakesItsSlot() throws {
        var desk = freshDesk()
        for (rank, id) in row.enumerated() {
            desk.rememberedSpaces[id] = .departed(space)
            desk.departedSlots[id] = .init(rank: rank)
        }
        let snapshot = try roundTrip(desk.snapshot())
        let record = snapshot.spaces.first { $0.id == "1" }
        #expect(record?.pending == row.map(\.raw))
        var next = freshDesk()
        // The scan's order, not the slots'.
        for id in [row[1], row[3], row[2], row[0]] {
            arrive(id, in: &next)
        }
        next.adopt(snapshot)
        #expect(members(next) == row)
    }

    /// A slot that outlived its filing — a minimize keeps it — is
    /// no restart's: a later `.restored` filing (a cross-session
    /// match, the away seed) arrives as a new window, not into it.
    @Test("a restored filing never inherits a stale slot")
    func staleSlotIsRetired() {
        var state = freshDesk()
        for id in row.dropFirst() { arrive(id, in: &state) }
        // Ranked stayers, as every departure leaves them.
        for (rank, id) in row.enumerated() {
            state.departedSlots[id] = .init(rank: rank)
        }
        state.remember(row[0], in: space)
        #expect(state.departedSlots[row[0]] == nil)
        arrive(row[0], in: &state)
        #expect(members(state).first != row[0])
    }
}
