import CoreGraphics
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The desk or the overview changes while the hand holds a window:
/// each is drawn in one place, and nothing stays behind (#4528).
@Suite("A held window in the Space overview (#4528)")
@MainActor
struct SpaceOverviewHoldTests {
    private func rig(
        still: Bool = false,
        _ change: (inout [[SpaceOverviewRig.Space]]) -> Void = { _ in }
    ) -> SpaceOverviewRig {
        var desk: [[SpaceOverviewRig.Space]] = [
            [
                .init(id: "1", windows: [1, 2, 3], isShown: true),
                .init(id: "2", windows: [4, 5]),
            ]
        ]
        change(&desk)
        let rig = SpaceOverviewRig(
            desk,
            still: still,
            size: SpaceOverviewRig.pairSize
        )
        rig.hasEdges = true
        rig.open()
        rig.rest()
        return rig
    }

    /// Holds window 1 over the right edge of window 4 for `seconds`.
    private func hold(
        _ rig: SpaceOverviewRig,
        _ seconds: Double = 0.3
    ) throws {
        let from = try #require(rig.middle(of: 1))
        let (column, index) = try #require(rig.model.place(of: WindowID(4)))
        let frame = try #require(
            column.spaces[index].window(WindowID(4))?.frame
        )
        let rect = rig.model.global(frame, in: index, of: column)
        #expect(rig.model.pickUp(WindowID(1), at: from))
        rig.model.drag(to: CGPoint(x: rect.maxX - 4, y: rect.midY))
        wait(rig, seconds)
    }

    private func wait(_ rig: SpaceOverviewRig, _ seconds: Double) {
        for _ in 0..<Int((seconds * 100).rounded()) {
            _ = rig.model.step(0.01)
        }
    }

    private func target(_ rig: SpaceOverviewRig) -> SpaceOverviewSpace {
        rig.model.columns[0].spaces[1]
    }

    @Test("a read keeps the room of the same landing, and the window in it")
    func rereads() throws {
        let rig = rig()
        try hold(rig, 2)
        let stood = try #require(target(rig).drawn[WindowID(1)])
        rig.desk[0][0].windows = [1, 2]
        rig.model.reload()
        #expect(rig.model.lift?.ids == [WindowID(1)])
        #expect(target(rig).windows.map(\.id.raw) == [4, 1, 5])
        #expect(rig.model.lift?.inHand.isEmpty == true)
        let stands = try #require(target(rig).drawn[WindowID(1)])
        // Through the screen and back, so to a rounding step.
        #expect(abs(stands.minX - stood.minX) < 0.01)
        #expect(abs(stands.width - stood.width) < 0.01)
        #expect(target(rig).flying.isEmpty)
        // The target closed: the landing is another one.
        rig.desk[0][1].windows = [5]
        rig.model.reload()
        #expect(rig.model.lift?.room == nil)
        #expect(!target(rig).makesRoom)
        #expect(rig.model.lift?.inHand.map(\.id.raw) == [1])
        #expect(rig.model.lift?.gather.x == 0)
    }

    /// The preview moves the Space's focused window to keep the one
    /// under the pointer where it is.
    @Test("a read that changed nothing leaves a row with room in place")
    func rowStays() throws {
        let rig = rig {
            $0[0][1].mode = .scrolling
            $0[0][1].width = 600
        }
        let column = rig.model.columns[0]
        for id in [UInt32(5), 4] {
            rig.model.select(WindowID(id), in: 1, of: column)
        }
        rig.rest()
        #expect(target(rig).focus == WindowID(4))
        try holdLeft(of: 5, rig)
        wait(rig, 0.3)
        #expect(target(rig).makesRoom)
        let pan = target(rig).pan
        rig.model.reload()
        #expect(target(rig).makesRoom)
        #expect(target(rig).pan == pan)
    }

    @Test("a row that snaps back lands the drop on what is there then")
    func snapsBack() throws {
        let rig = rig(still: true) {
            $0[0][1].mode = .scrolling
            $0[0][1].width = 600
        }
        target(rig).pan.jump(to: 400)
        try holdLeft(of: 5, rig)
        #expect(rig.model.lift?.over?.target == WindowID(5))
        // The fingers let go of the row.
        target(rig).pan.target = 0
        _ = rig.model.step(0.01)
        #expect(target(rig).pan.x == 0)
        rig.model.drop()
        let met = rig.swaps.last?.1 ?? rig.drops.last?.slot?.target
        #expect(met == WindowID(4))
    }

    /// Holds window 1 over the left edge of `id` in Space 2.
    private func holdLeft(of id: UInt32, _ rig: SpaceOverviewRig) throws {
        let from = try #require(rig.middle(of: 1))
        let frame = try #require(target(rig).window(WindowID(id))?.frame)
        let rect = rig.model.global(
            frame,
            in: 1,
            of: rig.model.columns[0]
        )
        #expect(rig.model.pickUp(WindowID(1), at: from))
        rig.model.drag(to: CGPoint(x: rect.minX + 4, y: rect.midY))
    }

    @Test("a read keeps the wait of the same landing")
    func keepsWait() throws {
        let rig = rig()
        try hold(rig, 0.2)
        rig.model.reload()
        #expect(rig.model.lift?.room == nil)
        wait(rig, 0.1)
        #expect(rig.model.lift?.room != nil)
    }

    @Test("a landing that is gone after a read takes no drop")
    func staleLanding() throws {
        let rig = rig()
        try hold(rig, 0.1)
        #expect(rig.model.lift?.landing != nil)
        rig.desk[0].removeLast()
        rig.model.reload()
        #expect(rig.model.lift?.landing == nil)
        rig.model.drop()
        #expect(rig.drops.isEmpty)
    }

    @Test("its last window gone, the stack rests on a Space again")
    func lastGone() throws {
        let rig = rig()
        try hold(rig, 0.1)
        rig.model.columns[0].offset.jump(to: 0.4)
        rig.desk[0][0].windows = [2, 3]
        rig.model.reload()
        #expect(rig.model.lift == nil)
        #expect(rig.model.columns[0].offset.target == 0)
    }

    @Test(
        "where the layout hides it, no room opens and it stays in the hand"
    )
    func behind() throws {
        let rig = rig { $0[0][1].hidesArrivals = true }
        try hold(rig, 1)
        #expect(rig.previews == 1)
        #expect(!target(rig).makesRoom)
        #expect(rig.model.lift?.inHand.map(\.id.raw) == [1])
        #expect(rig.model.lift?.room?.emptiesHand == false)
        rig.model.drop()
        #expect(rig.drops.count == 1)
    }

    @Test("typing meanwhile searches nothing and keeps the room")
    func typing() throws {
        let rig = rig()
        try hold(rig)
        rig.model.search("Window 5")
        #expect(rig.model.query.isEmpty)
        #expect(target(rig).makesRoom)
        #expect(rig.model.lift?.room != nil)
    }

    @Test("closing leaves no Space with room")
    func ends() throws {
        let rig = rig()
        try hold(rig)
        #expect(target(rig).makesRoom)
        rig.model.end()
        #expect(!target(rig).makesRoom)
        #expect(target(rig).windows.map(\.id.raw) == [4, 5])
    }

    /// Two screens wide, the row grows by the window that comes in.
    @Test("a full-screen window stays past the row that grew")
    func fullScreenTail() throws {
        let rig = rig {
            $0[0][1].mode = .scrolling
            $0[0][1].width = 600
            $0[0][1].fullScreen = [8]
        }
        try hold(rig)
        let space = target(rig)
        #expect(space.makesRoom)
        let tail = try #require(space.window(WindowID(8))?.frame)
        let row = space.inside.compactMap(\.frame).map(\.maxX).max() ?? 0
        #expect(tail.minX >= row + space.tailGap)
    }

    @Test("without motion a dropped window stands there at once")
    func still() throws {
        let rig = rig(still: true)
        try hold(rig)
        rig.model.drop()
        let space = target(rig)
        #expect(
            space.drawn[WindowID(1)] == space.window(WindowID(1))?.frame
        )
        #expect(space.drawn[WindowID(1)] != nil)
    }

    @Test("a held window's picture is asked for where its Space is not seen")
    func streams() throws {
        let rig = rig()
        try hold(rig, 0.1)
        let items = try #require(rig.model.lift?.inHand)
        let wants = SpaceOverviewStreams.held(items, pixelsPerPoint: 2)
        #expect(wants.map(\.window) == [WindowID(1)])
        #expect(wants.allSatisfy { $0.size.width > 0 })
    }

    @Test("the room takes one of two: the other goes on from where it is")
    func partly() throws {
        let rig = rig()
        rig.hides = [2]
        rig.model.togglePick(WindowID(1))
        rig.model.togglePick(WindowID(2))
        try hold(rig, 2)
        #expect(rig.model.lift?.room?.placed == [WindowID(1)])
        let held = try #require(rig.model.lift?.hand[WindowID(2)])
        rig.model.closeRoom()
        let item = try #require(
            rig.model.lift?.items.first { $0.id == WindowID(2) }
        )
        #expect(item.start == held.rect)
        #expect(item.startAt == rig.model.lift?.at)
    }
}
