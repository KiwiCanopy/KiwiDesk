import CoreGraphics
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

@Suite("The Space overview's scrolling and dragging (#4528)")
@MainActor
struct SpaceOverviewMotionTests {
    private func rig() -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2, 3]),
                .init(
                    id: "3",
                    windows: [4, 5, 6],
                    mode: .scrolling,
                    width: 600
                ),
            ],
            [.init(id: "4", windows: [7], isShown: true)],
        ])
        rig.open()
        return rig
    }

    private let middle = CGPoint(x: 500, y: 400)

    private func swipe(
        _ rig: SpaceOverviewRig,
        _ steps: [CGVector],
        at point: CGPoint,
        pause: Double = 0
    ) {
        rig.model.scroll(dx: 0, dy: 0, at: point, .began, time: 0)
        for (index, by) in steps.enumerated() {
            rig.model.scroll(
                dx: by.dx,
                dy: by.dy,
                at: point,
                .changed,
                time: Double(index + 1) / 60
            )
        }
        rig.model.scroll(
            dx: 0,
            dy: 0,
            at: point,
            .ended,
            time: Double(steps.count) / 60 + pause
        )
    }

    @Test("fingers move the stack one to one, then it rests on a Space")
    func stack() {
        let rig = rig()
        let column = rig.model.columns[0]
        let pitch = column.geometry.pitch(at: 0)
        rig.model.scroll(dx: 0, dy: 0, at: middle, .began, time: 0)
        rig.model.scroll(
            dx: 0,
            dy: -pitch / 4,
            at: middle,
            .changed,
            time: 0.1
        )
        #expect(abs(column.offset.x - 0.25) < 0.001)
        rig.model.scroll(dx: 0, dy: 0, at: middle, .ended, time: 1)
        // Let go slowly near where it was, it goes back.
        #expect(column.middle == 0)
        #expect(rig.space == "1")
    }

    @Test("a throw goes on to the next Space and takes the ring along")
    func thrown() {
        let rig = rig()
        swipe(
            rig,
            Array(repeating: CGVector(dx: 0, dy: -20), count: 6),
            at: middle
        )
        #expect(rig.space == "2")
        rig.rest()
        #expect(rig.model.columns[0].offset.x == 1)
    }

    @Test("a held finger throws nothing")
    func held() {
        let rig = rig()
        swipe(
            rig,
            Array(repeating: CGVector(dx: 0, dy: -20), count: 6),
            at: middle,
            pause: 0.5
        )
        #expect(rig.space == "1")
    }

    @Test("sideways scrolls a row that runs past its Space, alone")
    func sideways() {
        let rig = rig()
        swipe(rig, [CGVector(dx: -200, dy: 10)], at: middle)
        #expect(rig.model.columns[0].offset.x == 0)
        #expect(rig.model.columns[0].spaces[0].pan.x == 0)
        rig.model.press(.step(.down))
        rig.model.press(.step(.down))
        rig.rest()
        #expect(rig.space == "3")
        swipe(
            rig,
            Array(repeating: CGVector(dx: -60, dy: 0), count: 6),
            at: middle
        )
        #expect(rig.space == "3")
        #expect(rig.selected != 4)
        #expect(rig.model.columns[0].middle == 2)
    }

    @Test("a wheel steps one Space a notch, at most one in 0.12 s")
    func wheel() {
        let rig = rig()
        for time in [1.0, 1.05, 1.1] {
            rig.model.scroll(dx: 0, dy: -1, at: middle, .wheel, time: time)
        }
        #expect(rig.space == "2")
        rig.model.scroll(dx: 0, dy: -1, at: middle, .wheel, time: 1.2)
        #expect(rig.space == "3")
    }

    // MARK: dragging

    @Test("a window goes into the Space under it, across the screens")
    func drop() throws {
        let rig = rig()
        let from = try #require(rig.middle(of: 1))
        let to = try #require(rig.middle(of: 7))
        #expect(rig.model.pickUp(WindowID(1), at: from))
        rig.model.drag(to: to)
        #expect(rig.model.lift?.target == "4")
        rig.model.drop()
        #expect(rig.moves.count == 1)
        #expect(rig.space == "4")
        #expect(rig.selected == 1)
        #expect(rig.model.lift == nil)
    }

    @Test("its own Space and Esc put it back")
    func putBack() throws {
        let rig = rig()
        let from = try #require(rig.middle(of: 1))
        rig.model.pickUp(WindowID(1), at: from)
        rig.model.drag(to: CGPoint(x: from.x + 30, y: from.y))
        #expect(rig.model.lift?.target == nil)
        rig.model.drop()
        let to = try #require(rig.middle(of: 7))
        rig.model.pickUp(WindowID(1), at: from)
        rig.model.drag(to: to)
        rig.model.press(.escape)
        #expect(rig.moves.isEmpty)
        #expect(rig.model.lift == nil)
        #expect(rig.closes == 0)
    }

    @Test("a refused drop moves nothing and says why until the next act")
    func refused() throws {
        let rig = rig()
        rig.refusal = .sticky
        let from = try #require(rig.middle(of: 1))
        let to = try #require(rig.middle(of: 7))
        rig.model.pickUp(WindowID(1), at: from)
        rig.model.drag(to: to)
        #expect(rig.model.lift?.answer.refusal == .sticky)
        rig.model.drop()
        #expect(rig.moves.isEmpty)
        #expect(rig.deadKeys == 1)
        let words = DesktopsText.moveRefusal(.sticky)
        #expect(rig.model.refusal == words)
        #expect(rig.spoken.last == words)
        rig.model.press(.step(.down))
        #expect(rig.model.refusal == nil)
    }

    @Test("the desk is read while a window is in the hand, and it stays")
    func heldRead() throws {
        let rig = rig()
        let from = try #require(rig.middle(of: 1))
        rig.model.pickUp(WindowID(1), at: from)
        rig.desk[0].removeLast()
        rig.model.reload()
        #expect(rig.model.columns[0].spaces.count == 2)
        #expect(rig.model.lift?.ids == [WindowID(1)])
        rig.desk[0][0].windows.removeAll { $0 == 1 }
        rig.model.reload()
        #expect(rig.model.lift == nil)
    }

    /// Held at an edge, the stack stops wherever it was let go.
    @Test("after a drag scrolled it, the stack rests on a Space again")
    func dragScrollRests() throws {
        let rig = rig()
        let column = rig.model.columns[0]
        let from = try #require(rig.middle(of: 1))
        rig.model.pickUp(WindowID(1), at: from)
        rig.model.drag(to: CGPoint(x: 5, y: 799))
        for _ in 0..<20 { _ = rig.model.step(1 / 60) }
        #expect(column.offset.x != column.offset.x.rounded())
        rig.model.drop(cancel: true)
        rig.rest()
        #expect(column.offset.x == Double(column.middle))
    }

    @Test("a window flies home uncut, then stands cut again")
    func fliesHome() throws {
        let rig = SpaceOverviewRig(
            [
                [
                    .init(id: "1", windows: [1], isShown: true),
                    .init(id: "2", windows: [2]),
                ]
            ],
            still: false
        )
        rig.open()
        let from = try #require(rig.middle(of: 1))
        rig.model.pickUp(WindowID(1), at: from)
        rig.model.drag(to: CGPoint(x: from.x, y: from.y + 300))
        let space = rig.model.columns[0].spaces[0]
        rig.model.drop(cancel: true)
        #expect(space.flying == [WindowID(1)])
        rig.rest()
        #expect(space.flying.isEmpty)
        #expect(space.drawn[WindowID(1)] == space.window(WindowID(1))?.frame)
    }

    @Test("pulled past its end, a read leaves the stack there")
    func pulledRead() {
        let rig = rig()
        let column = rig.model.columns[0]
        column.offset.jump(to: -0.7)
        rig.model.reload()
        #expect(column.offset.x == -0.7)
    }

    @Test("a window cut at its Space's edge is not hit in the next one")
    func hitIsCut() throws {
        let rig = rig()
        let column = rig.model.columns[0]
        let space = column.spaces[0]
        let frame = try #require(space.drawn[WindowID(1)])
        space.drawn[WindowID(1)] = frame.offsetBy(dx: 0, dy: 500)
        let below = column.geometry.rect(1)
        let hit = column.hit(CGPoint(x: below.midX, y: below.minY + 5))
        #expect(hit?.space == 1)
        let whole = try #require(space.drawn[WindowID(1)])
        let cut = column.geometry.cut(whole, in: 0, pan: 0)
        #expect(cut.maxY == column.geometry.rect(0).maxY)
    }

    @Test("a full-screen window stands past the last, never dragged")
    func fullScreen() throws {
        let rig = SpaceOverviewRig([
            [
                .init(
                    id: "1",
                    windows: [1],
                    isShown: true,
                    fullScreen: [2]
                )
            ]
        ])
        rig.open()
        let column = rig.model.columns[0]
        let space = column.spaces[0]
        let frame = try #require(space.window(WindowID(2))?.frame)
        let gap = (frame.minX - 1000) * column.geometry.scale
        #expect(abs(gap - 24) < 0.01)
        #expect(!rig.model.pickUp(WindowID(2), at: .zero))
        rig.model.press(.step(.right))
        #expect(rig.selected == 2)
        rig.rest()
        let right = column.geometry.rect(frame, in: 0, pan: space.pan.x).maxX
        #expect(abs(right - (1000 - 24)) < 0.5)
    }

    // MARK: places

    @Test("grown, a Space's windows stand where they do on the desk")
    func grown() throws {
        let rig = rig()
        let column = rig.model.columns[0]
        column.zoom.jump(to: 1)
        let frame = try #require(
            column.spaces[0].window(WindowID(1))?.frame
        )
        #expect(
            column.geometry.rect(frame, in: 0, pan: 0)
                == CGRect(origin: .zero, size: SpaceOverviewRig.screen)
        )
    }

    @Test("the Spaces in view stream alone, the middle one first")
    func streams() {
        let rig = SpaceOverviewRig([
            (1...9).map {
                .init(
                    id: SpaceID("\($0)"),
                    windows: [UInt32($0)],
                    isShown: $0 == 5
                )
            }
        ])
        rig.open()
        let column = rig.model.columns[0]
        let wants = SpaceOverviewStreams.wants(
            spaces: column.spaces,
            geometry: column.geometry,
            offset: column.offset.target,
            pixelsPerPoint: 2
        )
        #expect(wants.first?.window == WindowID(5))
        #expect(Set(wants.map(\.window.raw)) == [4, 5, 6])
        #expect(wants.first?.size == CGSize(width: 1000, height: 800))
    }
}
