import Foundation
import Testing

@testable import KiwiDeskCore

/// The shared columns of a Scrolling row as `Space` writes them
/// (#4619): a row is written `"1 23 4"`, each digit a window and
/// each group a column.
@Suite("Shared columns in a Space (#4619)")
struct SpaceColumnTests {
    private func space(_ row: String, focused: Int? = nil) -> Space {
        var space = Space(id: "1", mode: .scrolling)
        for group in row.split(separator: " ") {
            let label = ColumnID()
            for digit in group {
                let id = WindowID(UInt32(String(digit))!)
                space.windows.append(id)
                if group.count > 1 { space.sharedColumns[id] = label }
            }
        }
        space.focused = focused.map { WindowID(UInt32($0)) }
        return space
    }

    private func row(_ space: Space, without out: Set<Int> = []) -> String {
        ColumnID.columns(
            of: space.windows.filter { !out.contains(Int($0.raw)) },
            labels: space.sharedColumns
        )
        .map { $0.map { "\($0.raw)" }.joined() }
        .joined(separator: " ")
    }

    private func id(_ raw: Int) -> WindowID { WindowID(UInt32(raw)) }
    private let all: (WindowID) -> Bool = { _ in true }

    @Test(
        "An arrival never splits a shared column",
        arguments: [
            (SpawnPlacement.first, "9 1 234 5"),
            (.beforeFocused, "1 9 234 5"),
            (.afterFocused, "1 234 9 5"),
            (.last, "1 234 5 9"),
        ]
    )
    func arrival(placement: SpawnPlacement, expected: String) {
        for focused in [2, 3, 4] {
            var space = space("1 234 5", focused: focused)
            space.insert(id(9), placement: placement)
            #expect(row(space) == expected)
        }
    }

    @Test(
        "An arrival in the focused column counts inside it",
        arguments: [
            (SpawnPlacement.first, "1 9234 5"),
            (.beforeFocused, "1 2934 5"),
            (.afterFocused, "1 2394 5"),
            (.last, "1 2349 5"),
        ]
    )
    func arrivalInside(placement: SpawnPlacement, expected: String) {
        var space = space("1 234 5", focused: 3)
        space.insertIntoFocusedColumn(
            id(9),
            position: placement,
            fresh: ColumnID(),
            isTiled: all
        )
        #expect(row(space) == expected)
    }

    @Test("It opens a shared column beside a window alone in its own")
    func arrivalSharesFirst() {
        var space = space("1 2 3", focused: 2)
        let fresh = ColumnID()
        space.insertIntoFocusedColumn(
            id(9),
            position: .afterFocused,
            fresh: fresh,
            isTiled: all
        )
        #expect(row(space) == "1 29 3")
        #expect(space.sharedColumns == [id(2): fresh, id(9): fresh])
        var empty = Space(id: "2", mode: .scrolling)
        empty.insertIntoFocusedColumn(
            id(9),
            position: .first,
            fresh: fresh,
            isTiled: all
        )
        #expect(row(empty) == "9")
        #expect(empty.sharedColumns.isEmpty)
    }

    @Test("A window moves to its own column first, then the neighbor")
    func moveToColumn() {
        var space = space("1 23 4")
        func move(_ raw: Int, _ delta: Int) -> Bool {
            space.moveToColumn(
                id(raw),
                delta: delta,
                fresh: ColumnID(),
                isTiled: all
            )
        }
        var moved = move(2, 1)
        #expect(moved)
        #expect(row(space) == "1 3 2 4")
        moved = move(2, 1)
        #expect(moved)
        #expect(row(space) == "1 3 42")
        moved = move(4, -1)
        #expect(moved)
        #expect(row(space) == "1 3 4 2")
        moved = move(2, 1)
        #expect(!moved)
        moved = move(1, -1)
        #expect(!moved)
        #expect(row(space) == "1 3 4 2")
    }

    @Test("A column trades places whole")
    func swapColumns() {
        var space = space("1 23 4")
        var moved = space.swapColumns(id(3), delta: 1, isTiled: all)
        #expect(moved)
        #expect(row(space) == "1 4 23")
        moved = space.swapColumns(id(3), delta: 1, isTiled: all)
        #expect(!moved)
        moved = space.swapColumns(id(1), delta: 1, isTiled: all)
        #expect(moved)
        #expect(row(space) == "4 1 23")
    }

    @Test("A swap trades slots, across columns too")
    func swap() {
        var space = space("1 23 4")
        space.swap(id(1), id(3))
        #expect(row(space) == "3 21 4")
        space.swap(id(3), id(4))
        #expect(row(space) == "4 21 3")
    }

    @Test(
        "Placed beside a window it gets a column beside the whole one",
        arguments: [
            (1, NeighborSide.after, 3, "234 1 5"),
            (5, .before, 3, "1 5 234"),
            (3, .after, 2, "1 24 3 5"),
            (2, .before, 4, "1 2 34 5"),
        ]
    )
    func place(window: Int, side: NeighborSide, target: Int, out: String) {
        var space = space("1 234 5")
        let wrote = space.place(id(window), side, id(target), isTiled: all)
        #expect(wrote)
        #expect(row(space) == out)
    }

    @Test("A move to an index keeps every other column whole")
    func moveToIndex() {
        var space = space("1 234 5")
        space.move(id(1), to: 2)
        #expect(row(space) == "234 1 5")
        space.move(id(5), to: 1)
        #expect(row(space) == "5 234 1")
        space.move(id(3), to: 0)
        #expect(row(space) == "3 5 24 1")
    }

    @Test(
        "A dropped bar item joins only between two mates",
        arguments: [
            ([1], "21345", "2134 5"),
            ([1], "23415", "234 1 5"),
            ([3], "13245", "1 324 5"),
            ([2], "13425", "1 342 5"),
            ([2], "13452", "1 34 5 2"),
            ([2, 3, 4], "15234", "1 5 234"),
            ([2, 3], "14523", "1 4 5 2 3"),
            ([4, 5], "14523", "1 4 5 23"),
            ([5, 2], "15234", "1 5 234"),
            ([1, 2], "34125", "34 1 2 5"),
            ([4, 5], "45123", "4 5 1 23"),
        ]
    )
    func barReorder(moved: [Int], stream: String, expected: String) {
        var space = space("1 234 5")
        space.reorder(
            tiled: stream.map { id(Int(String($0))!) },
            among: Set(space.windows),
            moving: moved.map(id)
        )
        #expect(row(space) == expected)
    }

    @Test("A rewrite leaves no float inside a shared column")
    func floatsStayOutside() {
        let float = id(9)
        let start = space("1 9 23 4")
        var swapped = start
        let traded = swapped.swapColumns(
            id(1),
            delta: 1,
            isTiled: { $0 != float }
        )
        #expect(traded)
        #expect(row(swapped) == "9 23 1 4")
        var pushed = start
        let wrapped = pushed.push(id(1), to: id(4), in: [1, 2, 3, 4].map(id))
        #expect(wrapped)
        #expect(row(pushed) == "9 23 4 1")
        var dropped = start
        dropped.reorder(
            tiled: [2, 3, 4, 1].map(id),
            among: Set([1, 2, 3, 4].map(id)),
            moving: [id(1)]
        )
        #expect(row(dropped) == "9 23 4 1")
    }

    @Test("A head that leaves and returns finds its column", arguments: 0..<6)
    func anyReturnOrder(order: Int) {
        var space = space("1 234 5")
        let labels = space.sharedColumns
        let ranks = Dictionary(
            uniqueKeysWithValues: space.windows.enumerated().map {
                ($1, $0)
            }
        )
        for raw in [4, 3, 2] { space.remove(id(raw)) }
        // A stranger opens behind what stayed.
        space.insert(id(9), after: id(1))
        let orders = [
            [2, 3, 4], [2, 4, 3], [3, 2, 4], [3, 4, 2], [4, 2, 3],
            [4, 3, 2],
        ]
        for raw in orders[order] {
            space.insert(
                id(raw),
                rank: ranks[id(raw)]!,
                ranks: ranks,
                column: labels[id(raw)]
            )
        }
        #expect(row(space).contains("234"))
        #expect(row(space).contains(" 9") && row(space).hasPrefix("1"))
    }

    @Test("A return goes back among its mates, past a stranger")
    func returnPastStranger() {
        var space = space("1 23", focused: 2)
        let label = space.sharedColumns[id(3)]
        space.remove(id(3))
        space.insert(id(9), placement: .afterFocused)
        #expect(row(space) == "1 2 9")
        space.insert(
            id(3),
            rank: 2,
            ranks: [id(1): 0, id(2): 1, id(3): 2],
            column: label
        )
        #expect(row(space) == "1 23 9")
    }

    @Test("A float between mates splits nothing")
    func floatBetween() {
        let space = space("1 234 5")
        #expect(row(space, without: [3]) == "1 24 5")
        #expect(row(space, without: [2]) == "1 34 5")
    }

    @Test("A trade into another Space takes the slot's column")
    func replaceAndSeat() {
        var one = space("1 23")
        one.replace(id(2), with: id(9))
        #expect(row(one) == "1 93")
        #expect(one.sharedColumns[id(2)] == nil)
        var two = space("1 23 9")
        two.seat(id(9), inSlotOf: id(3))
        two.remove(id(3))
        #expect(row(two) == "1 29")
    }

    @Test("Putting back keeps the place inside a column")
    func putBack() {
        var space = space("1 234 5")
        let label = space.sharedColumns[id(3)]
        space.remove(id(3))
        space.putBack(id(3), at: 2, column: label)
        #expect(row(space) == "1 234 5")
        space.remove(id(1))
        space.putBack(id(1), at: 1, column: nil)
        #expect(row(space) == "234 1 5")
    }

    @Test("Another layout ends the columns")
    func modeChange() {
        var workspaces = WorkspaceManager()
        workspaces.ensureSpace("1", mode: .scrolling)
        let shared = space("1 23")
        workspaces.withSpace("1") { $0 = shared }
        workspaces.setMode("1", .scrolling)
        #expect(workspaces["1"]?.sharedColumns.isEmpty == false)
        workspaces.setMode("1", .stack)
        #expect(workspaces["1"]?.sharedColumns.isEmpty == true)
    }

    @Test("A swap keeps a column whole around another one's floats")
    func swapAroundFloats() {
        var space = space("12 34 5678", focused: 1)
        let tiled: (WindowID) -> Bool = { ![3, 4].contains($0.raw) }
        let swapped = space.swapColumns(id(1), delta: 1, isTiled: tiled)
        #expect(swapped)
        #expect(row(space, without: [3, 4]) == "5678 12")
        let whole = Set(row(space).split(separator: " "))
        #expect(whole == ["12", "34", "5678"])
    }

    @Test("A floating mate does not pull its column back over a swap")
    func swapPastOwnFloat() {
        var space = space("1 23", focused: 1)
        let tiled: (WindowID) -> Bool = { $0.raw != 3 }
        let swapped = space.swapColumns(id(1), delta: 1, isTiled: tiled)
        #expect(swapped)
        #expect(row(space) == "23 1")
    }
}
