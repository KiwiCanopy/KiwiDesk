import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A shared Scrolling column outlives its windows' absence (#4619):
/// a departure, the pocketed row's place, a snapshot and an undo
/// step each keep the label.
@Suite("Shared columns across a departure (#4619)")
struct SharedColumnMemoryTests {
    private let label = ColumnID()
    private let space = SpaceID("1")

    private func id(_ raw: Int) -> WindowID { WindowID(UInt32(raw)) }

    private func open(_ raw: Int, in state: inout StateCoordinator) {
        state.apply(
            .windowCreated(
                ManagedWindow(
                    id: id(raw),
                    pid: 7,
                    appName: "App",
                    title: "\(raw)",
                    frame: CGRect(x: 0, y: 0, width: 400, height: 300)
                )
            )
        )
    }

    /// The row 1, 2+3+4, 5.
    private func fixture() -> StateCoordinator {
        var state = StateCoordinator(defaultSpace: space)
        state.workspaces.setMode(space, .scrolling)
        for raw in 1...5 { open(raw, in: &state) }
        let label = label
        let shared = (2...4).map(id)
        state.workspaces.withSpace(space) { row in
            row.windows = (1...5).map { WindowID(UInt32($0)) }
            for window in shared { row.sharedColumns[window] = label }
        }
        return state
    }

    private func columns(_ state: StateCoordinator) -> [[UInt32]] {
        let row = state.workspaces[space]!
        return ColumnID.columns(of: row.windows, labels: row.sharedColumns)
            .map { $0.map(\.raw) }
    }

    @Test(
        "A whole column comes back in any order",
        arguments: [[2, 3, 4], [4, 3, 2], [3, 4, 2], [4, 2, 3]]
    )
    func desktopSwitch(order: [Int]) {
        var state = fixture()
        for raw in order {
            state.apply(.windowDestroyed(id(raw), wasMinimized: false))
        }
        #expect(columns(state) == [[1], [5]])
        for raw in order { open(raw, in: &state) }
        #expect(columns(state) == [[1], [2, 3, 4], [5]])
    }

    @Test("A mode change ends the label of a window away")
    func forgotten() {
        var state = fixture()
        state.apply(.windowDestroyed(id(3), wasMinimized: false))
        #expect(state.departedColumns(in: space) == [id(3): label])
        state.forgetDepartedColumns(in: space)
        #expect(state.departedColumns(in: space).isEmpty)
        open(3, in: &state)
        #expect(columns(state) == [[1], [2, 4], [3], [5]])
    }

    @Test("A snapshot carries the label of a window here and away")
    func snapshot() throws {
        var state = fixture()
        state.apply(.windowDestroyed(id(3), wasMinimized: false))
        let data = try JSONEncoder().encode(state.snapshot())
        let snapshot = try JSONDecoder().decode(
            StateSnapshot.self,
            from: data
        )
        var fresh = StateCoordinator(defaultSpace: space)
        fresh.workspaces.setMode(space, .scrolling)
        for raw in [1, 2, 4, 5] { open(raw, in: &fresh) }
        fresh.adopt(snapshot)
        #expect(columns(fresh) == [[1], [2, 4], [5]])
        open(3, in: &fresh)
        #expect(columns(fresh).contains { Set($0) == [2, 3, 4] })
    }

    @Test("A replay moves a stranger off the inside of a column")
    func replayGathers() {
        var state = StateCoordinator(defaultSpace: space)
        state.workspaces.setMode(space, .scrolling)
        for raw in 1...3 { open(raw, in: &state) }
        state.adoptColumns([id(1): label, id(3): label], in: space)
        #expect(columns(state) == [[1, 3], [2]])
    }

    @Test("An unreadable label map costs only itself")
    func snapshotWithoutLabels() throws {
        let data = try JSONEncoder().encode(fixture().snapshot())
        let text = try #require(String(data: data, encoding: .utf8))
        let broken = text.replacingOccurrences(
            of: label.raw.uuidString,
            with: "no label"
        )
        #expect(broken != text)
        let snapshot = try JSONDecoder().decode(
            StateSnapshot.self,
            from: Data(broken.utf8)
        )
        #expect(snapshot.spaces.first?.windows == [1, 2, 3, 4, 5])
        #expect(snapshot.spaces.first?.sharedColumns == nil)
    }

    @Test("An away mate counts in the row sizes divide")
    func heldRow() {
        var state = fixture()
        for raw in [3, 4] {
            state.apply(.windowDestroyed(id(raw), wasMinimized: false))
        }
        let row = state.heldRow(
            of: SpaceArrangement(
                state.workspaces[space]!,
                sessionSizes: .none
            ),
            in: space,
            away: [id(3), id(4)]
        )
        #expect(
            row.runs(in: .scrolling, masterCount: 1).map { Array($0) }
                == [[id(1)], [id(2), id(3), id(4)], [id(5)]]
        )
    }

    @Test("An undo step takes a returning window back to its column")
    func undoStep() {
        var state = fixture()
        let live = SpaceArrangement(
            state.workspaces[space]!,
            sessionSizes: .none
        )
        state.workspaces.withSpace(space) { $0.remove(WindowID(3)) }
        let step = SpaceArrangement(
            state.workspaces[space]!,
            sessionSizes: .none
        )
        #expect(step.inserting(id(3), rank: 2, from: live) == live)
    }
}
