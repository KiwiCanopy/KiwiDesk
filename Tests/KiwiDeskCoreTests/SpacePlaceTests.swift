import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// The order write behind `move_to_window` (#4528): beside a member,
/// from its own place or from none, with a track's head kept whole.
@Suite("a window placed beside another (#4528)")
struct SpacePlaceTests {
    private func space(
        _ ids: [UInt32],
        mode: LayoutMode = .bsp,
        breaks: [UInt32] = []
    ) -> Space {
        var space = Space(id: "1", mode: mode)
        for id in ids { space.append(WindowID(id)) }
        space.trackBreaks = Set(breaks.map { WindowID($0) })
        return space
    }

    private func w(_ id: UInt32) -> WindowID { WindowID(id) }

    private func row(_ space: Space) -> [UInt32] { space.windows.map(\.raw) }

    @Test(
        "a member lands on the side asked for, from either direction",
        arguments: [
            (UInt32(1), NeighborSide.after, UInt32(3), [2, 3, 1, 4]),
            (1, .before, 3, [2, 1, 3, 4]),
            (4, .after, 2, [1, 2, 4, 3]),
            (4, .before, 2, [1, 4, 2, 3]),
            (2, .after, 4, [1, 3, 4, 2]),
            (3, .before, 1, [3, 1, 2, 4]),
        ] as [(UInt32, NeighborSide, UInt32, [UInt32])]
    )
    func member(
        id: UInt32,
        side: NeighborSide,
        target: UInt32,
        order: [UInt32]
    ) {
        var space = space([1, 2, 3, 4])
        let moved = space.place(WindowID(id), side, WindowID(target)) { _ in
            true
        }
        #expect(moved)
        #expect(row(space) == order)
    }

    @Test("an arrival lands there too, and a stranger's side is none")
    func arrival() {
        var space = space([1, 2])
        #expect(space.place(w(9), .before, w(2)) { _ in true })
        #expect(row(space) == [1, 9, 2])
        #expect(!space.place(w(8), .after, w(7)) { _ in true })
        #expect(!space.place(w(1), .after, w(1)) { _ in true })
        #expect(row(space) == [1, 9, 2])
    }

    /// A float between two tiles is no neighbor.
    @Test("a window already there changes nothing")
    func alreadyThere() {
        var space = space([1, 5, 2, 3])
        space.maximized = Maximize(window: w(3))
        let tiled: (WindowID) -> Bool = { $0 != WindowID(5) }
        let before = space.place(w(1), .before, w(2), isTiled: tiled)
        let after = space.place(w(3), .after, w(2), isTiled: tiled)
        #expect(!before && !after)
        #expect(row(space) == [1, 5, 2, 3])
        #expect(space.maximized != nil)
        let moved = space.place(w(3), .before, w(2), isTiled: tiled)
        #expect(moved)
        #expect(space.maximized == nil)
    }

    /// #966: the row's rest was measured at a slot a reorder moves.
    @Test("a reorder lets go of the scroll slot, an arrival keeps it")
    func scrollSlot() {
        var space = space([1, 2, 3], mode: .scrolling)
        space.scrollRest = ScrollRest(
            offset: 40,
            focus: w(1),
            position: 40,
            restingOn: nil
        )
        space.place(w(9), .after, w(3)) { _ in true }
        #expect(space.scrollRest?.slot != nil)
        space.place(w(1), .after, w(3)) { _ in true }
        #expect(space.scrollRest == ScrollRest(offset: 40))
    }

    @Test("a member keeps its own height")
    func sizes() {
        var space = space([1, 2, 3], mode: .stack)
        space.stackWeights[w(1)] = 2
        space.place(w(1), .after, w(3)) { _ in true }
        #expect(space.stackWeights == [w(1): 2])
    }

    /// Tracks [1 2] [3 4].
    @Test("before a track's head it becomes the head")
    func trackHead() {
        var space = space([1, 2, 3, 4], mode: .track, breaks: [1, 3])
        space.trackWeights = [w(1): 2, w(3): 5]
        space.place(w(2), .before, w(3)) { _ in true }
        #expect(row(space) == [1, 2, 3, 4])
        #expect(space.trackBreaks == Set([1, 2].map(w)))
        #expect(space.trackWeights == [w(1): 2, w(2): 5])
    }

    @Test("a head that leaves hands its track to the next window")
    func leavingHead() {
        var space = space([1, 2, 3, 4], mode: .track, breaks: [3])
        // The array's first head needs no break to be one.
        space.trackWeights = [w(1): 2, w(3): 5]
        space.place(w(1), .after, w(4)) { _ in true }
        #expect(row(space) == [2, 3, 4, 1])
        #expect(space.trackBreaks == Set([2, 3].map(w)))
        #expect(space.trackWeights == [w(2): 2, w(3): 5])
    }

    /// 8 floats between the head and its track's next tile.
    @Test("a leaving head hands its track past a float")
    func leavingHeadPastFloat() {
        var space = space([1, 2, 8, 3], mode: .track, breaks: [2])
        space.trackWeights = [w(2): 5]
        space.place(w(2), .after, w(1)) { $0 != w(8) }
        #expect(row(space) == [1, 2, 8, 3])
        #expect(space.trackBreaks.contains(w(3)))
        #expect(!space.trackBreaks.contains(w(8)))
        #expect(space.trackWeights == [w(3): 5])
    }

    @Test("before the first window of all it takes the first track")
    func firstTrack() {
        var space = space([1, 2, 3], mode: .track, breaks: [3])
        space.trackWeights = [w(1): 2, w(3): 5]
        space.place(w(3), .before, w(1)) { _ in true }
        #expect(row(space) == [3, 1, 2])
        #expect(space.trackBreaks.isEmpty)
        #expect(space.trackWeights == [w(3): 2])
    }

    /// #1387: a break leaving with its holder ends the hand-off.
    @Test("a handed head's break becomes the newcomer's own")
    func handedHead() {
        var space = space([1, 2, 3], mode: .track, breaks: [1, 3])
        space.markHandedBreak(of: w(3))
        space.place(w(9), .before, w(3)) { _ in true }
        #expect(space.trackBreaks == Set([1, 9].map(w)))
        #expect(space.handedBreaks.isEmpty)
    }
}
