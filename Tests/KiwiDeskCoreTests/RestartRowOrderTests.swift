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
        next.apply(.windowDestroyed(row[3], wasMinimized: false))
        #expect(next.rememberedSpaces[row[3]] == .departed(space))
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
        // Its next departure returns it to the same place.
        let ranks = row.map { next.departedSlots[$0]?.rank }
        #expect(ranks == Array(row.indices))
    }

    /// A carried window the scan filed into another Space stays
    /// there: seating orders a Space, it moves nothing across.
    @Test("a carried window the scan filed elsewhere stays there")
    func trackedPendingElsewhereStays() throws {
        var desk = freshDesk()
        for (rank, id) in row.enumerated() {
            desk.rememberedSpaces[id] = .departed(space)
            desk.departedSlots[id] = .init(rank: rank)
        }
        let snapshot = try roundTrip(desk.snapshot())
        var next = freshDesk()
        for id in row { arrive(id, in: &next) }
        next.workspaces.add(row[1], to: SpaceID(2))
        next.adopt(snapshot)
        #expect(next.workspaces.space(of: row[1]) == SpaceID(2))
        #expect(members(next) == [row[0], row[2], row[3]])
    }

    /// A held Space's filings rank after the row the replay
    /// restored there, as its capture listed them.
    @Test("a held Space's filing ranks after the restored row")
    func heldFilingRanksAfterTheRow() throws {
        var next = freshDesk()
        next.adopt(try shownCapture())
        let held = WindowID(900_900)
        next.refilePending([held], in: space)
        arrive(held, in: &next)
        for id in row { arrive(id, in: &next) }
        #expect(members(next) == row + [held])
    }

    /// The same where the row is tracked at the replay, its slots
    /// held by members rather than filings.
    @Test("a held filing ranks after a tracked row")
    func heldFilingRanksAfterTrackedRow() throws {
        let capture = try shownCapture()
        var next = freshDesk()
        for id in row { arrive(id, in: &next) }
        next.adopt(capture)
        let held = WindowID(900_900)
        next.refilePending([held], in: space)
        #expect(next.departedSlots[held]?.rank == row.count)
    }

    /// A wake replays a capture taken before the sleep: a head
    /// that departed since keeps its departure record whole, so
    /// the break it handed stays revocable, never promoted.
    @Test("a wake keeps a departure newer than its capture")
    func wakeKeepsTheDeparture() throws {
        let capture = try shownCapture()
        var live = freshDesk()
        for id in row { arrive(id, in: &live) }
        live.workspaces.setMode(space, .track)
        live.workspaces.withSpace(space) {
            $0.windows = row
            $0.trackBreaks = [row[0]]
        }
        live.apply(.windowDestroyed(row[0], wasMinimized: false))
        let record = try #require(live.departedSlots[row[0]])
        #expect(record.handedTo == row[1])
        live.adopt(capture.droppingPending())
        #expect(live.rememberedSpaces[row[0]] == .departed(space))
        // The record keeps its hand-off link, which a retire spends
        // promoting the holder.
        #expect(live.departedSlots[row[0]] == record)
    }

    /// A window moved to another Space since a wake's capture takes
    /// no rank from the captured row: the move gave up its slot.
    @Test("a wake ranks no window moved to another Space")
    func wakeLeavesAMovedWindowUnranked() throws {
        let capture = try shownCapture()
        var live = freshDesk()
        for id in row { arrive(id, in: &live) }
        live.apply(.windowDestroyed(row[0], wasMinimized: false))
        let moved = live.redirectDeparture(of: row[0], to: SpaceID(2))
        #expect(moved)
        #expect(live.departedSlots[row[0]] == nil)
        live.adopt(capture.droppingPending())
        #expect(live.rememberedSpaces[row[0]] == .departed(SpaceID(2)))
        #expect(live.departedSlots[row[0]] == nil)
    }

    /// A tracked member keeps its rank whatever an old filing of
    /// it names: a live window's memory outlives its arrival.
    @Test("a tracked member ranks despite a stale filing")
    func trackedMemberRanksDespiteStaleFiling() throws {
        let capture = try shownCapture()
        var live = freshDesk()
        for id in row { arrive(id, in: &live) }
        live.rememberedSpaces[row[0]] = .departed(SpaceID(2))
        live.adopt(capture.droppingPending())
        #expect(live.departedSlots[row[0]]?.rank == 0)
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
