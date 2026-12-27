import CoreGraphics
import Testing

@testable import KiwiDesk

/// A drag moves a row among its own list's alone (#4152 ▸ lane 8):
/// the lineups of one screen count, drawn between other groups.
@MainActor
@Suite("A drag stays in its own list (#4152)")
struct ListReorderTests {
    /// a, b, c of one group, then x, y of the next.
    private func reorder() -> ListReorder<String> {
        let reorder = ListReorder<String>(listSpace: "test")
        for (row, id) in ["a", "b", "c", "x", "y"].enumerated() {
            reorder.rowFrames[id] = CGRect(
                x: 0,
                y: CGFloat(row) * 50 + (row > 2 ? 40 : 0),
                width: 300,
                height: 44
            )
        }
        return reorder
    }

    private let group = ["a", "b", "c"]

    @Test(
        "a drag past an end stops at the first or last place",
        arguments: [
            ("a", CGFloat(215), ["b", "c", "a"]),
            ("a", 900, ["b", "c", "a"]),
            ("c", -300, ["c", "a", "b"]),
        ]
    )
    func stopsAtTheEnds(id: String, y: CGFloat, expected: [String]) {
        let reorder = reorder()
        reorder.retarget(
            id,
            at: CGPoint(x: 20, y: y),
            in: group,
            reduceMotion: true
        )
        #expect(reorder.dragOrder == expected)
    }

    /// The Spaces page closes a Space's settings as a drag starts
    /// (#4152): the rows move from under the pointer that holds one.
    @Test("a paused drag holds its order, then counts from the shift")
    func pausesAndShifts() {
        let reorder = reorder()
        func drag(to y: CGFloat) {
            reorder.retarget(
                "a",
                at: CGPoint(x: 20, y: y),
                in: group,
                reduceMotion: true
            )
        }
        reorder.dragged = "a"
        reorder.pause()
        drag(to: 900)
        #expect(reorder.dragOrder == nil)
        // The row stands 300 above the pointer: on itself, it moves
        // nowhere; one row on, it passes b alone.
        reorder.resume(shiftedBy: -300)
        drag(to: 322)
        #expect(reorder.dragOrder == nil)
        drag(to: 380)
        #expect(reorder.dragOrder == ["b", "a", "c"])
        // The next drag starts afresh, here past b's midpoint, and so
        // does one after a drag that ended while paused.
        for paused in [false, true] {
            if paused { reorder.pause() }
            reorder.dragged = nil
            reorder.dragOrder = nil
            reorder.dragged = "a"
            drag(to: 80)
            #expect(reorder.dragOrder == ["b", "a", "c"], "\(paused)")
        }
    }

    @Test("only the dragged group draws the live order")
    func displaysOneGroup() {
        let reorder = reorder()
        reorder.dragOrder = ["b", "a", "c"]
        #expect(reorder.displayed(group) == ["b", "a", "c"])
        #expect(reorder.displayed(["x", "y"]) == ["x", "y"])
    }

    @Test("a drop writes one changed order, never another list's")
    func commitWritesItsOwn() {
        let reorder = reorder()
        var writes: [[String]] = []
        reorder.dragOrder = ["b", "a", "c"]
        reorder.commit(group) { writes.append($0) }
        #expect(writes == [["b", "a", "c"]])
        #expect(reorder.dragOrder == nil)
        reorder.dragOrder = group
        reorder.commit(group) { writes.append($0) }
        // A row deleted under the drag: the order is no longer its.
        reorder.dragOrder = ["b", "a", "c"]
        reorder.commit(["a", "b"]) { writes.append($0) }
        #expect(writes.count == 1)
        #expect(reorder.dragOrder == nil)
    }
}
