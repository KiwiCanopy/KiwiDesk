import CoreGraphics
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Dropping windows next to another, as a swap or into a Space, and
/// the room made for them while the pointer rests (#4528).
@Suite("Drops in the Space overview (#4528)")
@MainActor
struct SpaceOverviewDropTests {
    /// Three tiles in the shown Space, two in the next one.
    private func rig(
        _ change: (inout [[SpaceOverviewRig.Space]]) -> Void = { _ in }
    ) -> SpaceOverviewRig {
        var desk: [[SpaceOverviewRig.Space]] = [
            [
                .init(id: "1", windows: [1, 2, 3], isShown: true),
                .init(id: "2", windows: [4, 5]),
            ]
        ]
        change(&desk)
        let rig = SpaceOverviewRig(desk, size: SpaceOverviewRig.pairSize)
        rig.hasEdges = true
        rig.open()
        rig.rest()
        return rig
    }

    /// A point of window `id` at rest, `share` of its width in.
    private func point(
        _ rig: SpaceOverviewRig,
        _ id: UInt32,
        _ share: CGFloat
    ) throws -> CGPoint {
        let (column, index) = try #require(rig.model.place(of: WindowID(id)))
        let space = column.spaces[index]
        let window = try #require(
            space.atRest.first { $0.id == WindowID(id) }
        )
        let rect = rig.model.global(
            try #require(window.frame),
            in: index,
            of: column
        )
        return CGPoint(x: rect.minX + rect.width * share, y: rect.midY)
    }

    private func lift(
        _ rig: SpaceOverviewRig,
        _ id: UInt32,
        to point: CGPoint
    ) throws {
        let from = try #require(rig.middle(of: id))
        #expect(rig.model.pickUp(WindowID(id), at: from))
        rig.model.drag(to: point)
    }

    private func wait(_ rig: SpaceOverviewRig, _ seconds: Double) {
        for _ in 0..<Int((seconds * 100).rounded()) {
            _ = rig.model.step(0.01)
        }
    }

    // MARK: where it goes

    @Test(
        "an edge goes next to the window, its middle swaps",
        arguments: [
            (0.05, SpaceOverviewLanding.beside(WindowID(4), .before, "2")),
            (0.5, .swap(WindowID(4), "2")),
            (0.95, .beside(WindowID(4), .after, "2")),
        ]
    )
    func zones(_ share: CGFloat, _ expected: SpaceOverviewLanding) throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 4, share))
        #expect(rig.model.lift?.landing == expected)
        rig.model.drop()
        switch expected {
        case .swap:
            #expect(rig.swaps.map(\.0) == [WindowID(1)])
            #expect(rig.swaps.map(\.1) == [WindowID(4)])
            #expect(rig.drops.isEmpty)
        default:
            #expect(rig.drops.map(\.ids) == [[1]])
            #expect(rig.drops.first?.slot == expected.slot)
            #expect(rig.swaps.isEmpty)
            #expect(rig.selected == 1)
            #expect(rig.space == "2")
        }
    }

    @Test("a place that changes nothing is no landing")
    func stays() throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 2, 0.02))
        #expect(rig.model.lift?.over == .beside(WindowID(2), .before, "1"))
        #expect(rig.model.lift?.landing == nil)
        wait(rig, 1)
        #expect(rig.previews == 0)
        rig.model.drag(to: try point(rig, 1, 0.5))
        #expect(rig.model.lift?.landing == nil)
        rig.model.drag(to: try point(rig, 3, 0.98))
        #expect(rig.model.lift?.landing?.target == WindowID(3))
        rig.model.drop()
        #expect(rig.desk[0][0].windows == [2, 3, 1])
    }

    // MARK: the room

    @Test("room is made after a quarter second of rest, once")
    func room() throws {
        let rig = rig()
        let at = try point(rig, 4, 0.95)
        try lift(rig, 1, to: at)
        wait(rig, 0.2)
        #expect(rig.previews == 0)
        let space = rig.model.columns[0].spaces[1]
        #expect(!space.makesRoom)
        wait(rig, 0.1)
        #expect(rig.previews == 1)
        #expect(space.windows.map(\.id.raw) == [4, 1, 5])
        #expect(space.atRest.map(\.id.raw) == [4, 5])
        #expect(rig.model.lift?.inHand.isEmpty == true)
        #expect(rig.drops.isEmpty)
        wait(rig, 1)
        #expect(rig.previews == 1)
    }

    @Test("another landing starts the wait anew")
    func waitsAgain() throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 4, 0.95))
        wait(rig, 0.2)
        rig.model.drag(to: try point(rig, 5, 0.95))
        wait(rig, 0.2)
        #expect(rig.previews == 0)
        wait(rig, 0.1)
        #expect(rig.previews == 1)
    }

    /// Two tiles share the Space by halves, three by thirds: the gap
    /// for window 1 reaches over what is window 5's place at rest.
    @Test("in the gap it opened the room stays, past it it closes")
    func staysInGap() throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 4, 0.95))
        wait(rig, 0.3)
        let space = rig.model.columns[0].spaces[1]
        let gap = try #require(space.window(WindowID(1))?.frame)
        let rect = rig.model.global(gap, in: 1, of: rig.model.columns[0])
        let inside = CGPoint(x: rect.maxX - 2, y: rect.midY)
        rig.model.drag(to: inside)
        #expect(rig.model.lift?.over?.target == WindowID(5))
        wait(rig, 0.5)
        #expect(space.makesRoom)
        #expect(
            rig.model.lift?.landing == .beside(WindowID(4), .after, "2")
        )
        // Within the slack.
        rig.model.drag(to: CGPoint(x: rect.maxX + 3, y: rect.midY))
        wait(rig, 0.5)
        #expect(space.makesRoom)
        rig.model.drag(to: CGPoint(x: rect.maxX + 30, y: rect.midY))
        wait(rig, 0.05)
        #expect(space.makesRoom)
        wait(rig, 0.07)
        #expect(!space.makesRoom)
        #expect(space.windows.map(\.id.raw) == [4, 5])
        #expect(rig.model.lift?.inHand.map(\.id.raw) == [1])
    }

    @Test("let go outside the room, it goes where the pointer is")
    func dropsOutside() throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 4, 0.05))
        wait(rig, 0.3)
        #expect(rig.model.lift?.room != nil)
        rig.model.drag(to: try point(rig, 5, 0.95))
        rig.model.drop()
        #expect(rig.drops.first?.slot == .init(WindowID(5), .after))
    }

    @Test("the preview is what the drop then does")
    func dropsAsShown() throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 4, 0.95))
        wait(rig, 0.3)
        let shown = rig.model.columns[0].spaces[1].windows
        let drawn = rig.model.columns[0].spaces[1].drawn
        rig.model.drop()
        // Before the next step: no frame without the window.
        #expect(rig.model.columns[0].spaces[1].drawn == drawn)
        #expect(!rig.model.columns[0].spaces[1].makesRoom)
        #expect(
            rig.model.columns[0].spaces[1].windows.map(\.frame)
                == shown.map(\.frame)
        )
        #expect(rig.model.columns[0].spaces[0].windows.count == 2)
    }

    @Test("Esc closes the room and moves nothing")
    func cancels() throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 4, 0.95))
        wait(rig, 0.3)
        rig.model.press(.escape)
        #expect(rig.model.lift == nil)
        #expect(rig.drops.isEmpty)
        for space in rig.model.columns[0].spaces {
            #expect(!space.makesRoom)
        }
        #expect(
            rig.model.columns[0].spaces[1].windows.map(\.id.raw) == [4, 5]
        )
    }

    @Test("while the stack scrolls no room opens, and an open one closes")
    func scrolling() throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 4, 0.95))
        wait(rig, 0.3)
        let column = rig.model.columns[0]
        #expect(column.spaces[1].makesRoom)
        let pan = column.spaces[1].pan
        column.spaces[1].pan.velocity = 50
        _ = rig.model.stepLift(0.01, scrolls: false)
        #expect(!column.spaces[1].makesRoom)
        #expect(rig.model.lift?.rested == 0)
        column.spaces[1].pan = pan
        _ = rig.model.stepLift(0.2, scrolls: true)
        #expect(rig.model.lift?.rested == 0)
        #expect(rig.previews == 1)
    }

    @Test("a swap moves nothing before the drop")
    func swap() throws {
        let rig = rig()
        try lift(rig, 1, to: point(rig, 4, 0.5))
        wait(rig, 0.3)
        #expect(rig.previews == 0)
        #expect(rig.model.lift?.swap == .swap(WindowID(4), "2"))
        #expect(rig.model.lift?.room?.emptiesHand == true)
        #expect(!rig.model.columns[0].spaces.contains { $0.makesRoom })
        rig.model.drag(to: try point(rig, 5, 0.95))
        wait(rig, 0.25)
        #expect(rig.model.lift?.swap == nil)
    }
}
