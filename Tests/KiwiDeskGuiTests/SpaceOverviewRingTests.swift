import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Which windows the rings go behind (#4528).
@Suite("The rings behind covering windows (#4528)")
@MainActor
struct SpaceOverviewRingTests {
    /// Two tiles, 1 selected, and one float over both.
    private func rig(
        _ float: CGRect,
        lacksPictures: Bool = false
    ) -> SpaceOverviewRig {
        var space = SpaceOverviewRig.Space(id: "1", windows: [1, 2])
        space.isShown = true
        space.floats = [3]
        space.floatFrame = float
        let rig = SpaceOverviewRig([[space]], lacksPictures: lacksPictures)
        rig.open()
        rig.rest()
        return rig
    }

    private func view(_ rig: SpaceOverviewRig) -> SpaceOverviewView {
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: SpaceOverviewArt(),
            look: SpaceBarLook(),
            ringHex: "#FFFFFF",
            showsLine: true
        )
        view.draw()
        return view
    }

    /// What the window layers hold, back to front.
    private func order(_ view: SpaceOverviewView) -> [String] {
        let all =
            (view.windows.sublayers ?? []) + (view.air.layer?.sublayers ?? [])
        return all.map { layer in
            if layer === view.ring { return "ring" }
            if layer === view.ringGap { return "gap" }
            if layer === view.hover { return "hover" }
            let id = view.windowLayers.first { $0.value.box === layer }?.key
            return id.map { "\($0.raw)" } ?? "?"
        }
    }

    private let middle = CGRect(x: 400, y: 200, width: 200, height: 200)

    @Test(
        "the ring goes behind a float, over the neighbour",
        arguments: [false, true]
    )
    func behindFloat(lacksPictures: Bool) {
        let rig = rig(middle, lacksPictures: lacksPictures)
        #expect(rig.selected == 1)
        #expect(order(view(rig)) == ["1", "2", "gap", "ring", "3"])
    }

    @Test("without a cover the ring stays over everything")
    func inFront() {
        let rig = rig(CGRect(x: 600, y: 200, width: 200, height: 200))
        let view = view(rig)
        #expect(order(view) == ["1", "2", "3"])
        #expect(view.ring.superlayer === view.marks)
        #expect(view.ringGap.superlayer === view.marks)
    }

    @Test(
        "a covered window keeps its ring in front",
        arguments: [
            CGRect(x: -20, y: -20, width: 560, height: 840),
            // Exactly its own size.
            CGRect(x: 0, y: 0, width: 500, height: 800),
        ]
    )
    func covered(float: CGRect) {
        let rig = rig(float)
        let view = view(rig)
        #expect(order(view) == ["1", "2", "3"])
        #expect(view.ring.superlayer === view.marks)
    }

    @Test("the pointer's ring goes behind the float too")
    func pointer() {
        let rig = rig(middle)
        rig.model.hover = WindowID(2)
        #expect(
            order(view(rig)) == ["1", "2", "gap", "ring", "hover", "3"]
        )
    }

    @Test("a selected float takes the ring back to the front")
    func comesBack() {
        let rig = rig(middle)
        let view = view(rig)
        #expect(view.ring.superlayer === view.windows)
        rig.model.selection?.window = WindowID(3)
        view.draw()
        #expect(order(view) == ["1", "2", "3"])
        #expect(view.ring.superlayer === view.marks)
        #expect(view.ringGap.superlayer === view.marks)
    }

    @Test("a drop's ring stays over the windows")
    func drop() throws {
        let rig = rig(middle)
        let view = view(rig)
        let point = try #require(rig.middle(of: 2))
        #expect(rig.model.pickUp(WindowID(2), at: point))
        view.draw()
        #expect(view.ring.superlayer === view.marks)
    }

    /// The rest of window 1's edge is 2600 points long: the top 500
    /// and what the float leaves of both sides.
    @Test(
        "the ring goes behind while a fifth of it shows",
        arguments: [(5, false), (15, true)]
    )
    func fifth(top: CGFloat, isBehind: Bool) {
        let rig = rig(CGRect(x: -20, y: top, width: 560, height: 840))
        let view = view(rig)
        #expect((view.ring.superlayer === view.windows) == isBehind)
    }

    @Test("rings that come back keep one order")
    func oneOrder() {
        let rig = rig(middle)
        let view = view(rig)
        #expect(view.marks.sublayers?.count == 1)
        rig.model.selection?.window = WindowID(3)
        view.draw()
        let rings = view.marks.sublayers ?? []
        #expect(
            rings.elementsEqual([view.ringGap, view.ring, view.hover]) {
                $0 === $1
            }
        )
    }

    @Test("a window flying home passes over another Space's ring")
    func flying() throws {
        let rig = SpaceOverviewRig(
            [
                [
                    .init(id: "1", windows: [1], isShown: true),
                    .init(id: "2", windows: [2]),
                ]
            ],
            // With Reduce motion on, nothing flies.
            still: false
        )
        rig.open()
        rig.rest()
        let view = view(rig)
        #expect(view.ring.superlayer === view.marks)
        let from = try #require(rig.middle(of: 2))
        let over = try #require(rig.middle(of: 1))
        #expect(rig.model.pickUp(WindowID(2), at: from))
        // So far up that window 1 still shows below it.
        rig.model.drag(to: CGPoint(x: over.x, y: over.y - 80))
        rig.model.drop(cancel: true)
        view.draw()
        #expect(rig.model.columns[0].spaces[1].flying == [WindowID(2)])
        #expect(order(view) == ["1", "gap", "ring", "2"])
        #expect(view.ring.superlayer === view.windows)
        let box = try #require(view.windowLayers[WindowID(2)]?.box)
        #expect(box.superlayer === view.air.layer)
        // Selected on the way, its own ring goes along.
        rig.model.select(WindowID(2), in: 1, of: rig.model.columns[0])
        view.draw()
        #expect(order(view) == ["1", "2", "gap", "ring"])
        #expect(view.ring.superlayer === view.air.layer)
        rig.rest()
        view.draw()
        #expect(view.ring.superlayer === view.marks)
        #expect(box.superlayer === view.windows)
    }

    /// One edge at one place, reached from two starts.
    @Test("a cover that ends on the same edge covers it, at any scale")
    func sameEdge() {
        let window = CGRect(x: 864, y: 32, width: 864, height: 1085)
        let float = CGRect(x: 13, y: 47, width: 1715, height: 1070)
        for step in 0..<40 {
            let scale = 0.31 + CGFloat(step) * 0.0137
            for shift in 0..<20 {
                let by = CGFloat(shift) * 7.3 - 61.7
                func drawn(_ rect: CGRect) -> CGRect {
                    CGRect(
                        x: by + rect.minX * scale,
                        y: by + rect.minY * scale,
                        width: rect.width * scale,
                        height: rect.height * scale
                    )
                }
                let share = SpaceOverviewRing.share(
                    of: drawn(window),
                    leftBy: [drawn(float)],
                    in: CGRect(x: -2000, y: -2000, width: 6000, height: 6000)
                )
                // The top and 15 points of each side.
                #expect(abs(share - 894.0 / 3898) < 0.01, "\(scale) \(by)")
            }
        }
    }

    @Test("an edge past the screen is none in sight")
    func offScreen() {
        let screen = CGRect(x: 0, y: 0, width: 100, height: 200)
        let half = CGRect(x: 50, y: 50, width: 100, height: 100)
        for (x, y) in [(50, 50), (-50, 50), (0, -50), (0, 150)] {
            let half = CGRect(x: x, y: y, width: 100, height: 100)
            let share = SpaceOverviewRing.share(
                of: half,
                leftBy: [],
                in: screen
            )
            #expect(share == 0.5, "\(half)")
        }
        let cover = CGRect(x: 40, y: 40, width: 70, height: 120)
        #expect(
            SpaceOverviewRing.share(of: half, leftBy: [cover], in: screen) == 0
        )
    }

    @Test("the share is what the windows leave of the way round")
    func share() {
        let ring = CGRect(x: 0, y: 0, width: 100, height: 100)
        func share(_ covers: CGRect...) -> CGFloat {
            SpaceOverviewRing.share(of: ring, leftBy: covers, in: ring)
        }
        #expect(share() == 1)
        #expect(share(CGRect(x: 40, y: 40, width: 20, height: 20)) == 1)
        #expect(share(ring) == 0)
        // Two that overlap over the top edge count once.
        let left = CGRect(x: 0, y: -10, width: 60, height: 20)
        let right = CGRect(x: 40, y: -10, width: 60, height: 20)
        #expect(abs(share(left, right) - 0.7) < 0.01)
        // All but the top strip.
        #expect(
            abs(share(CGRect(x: -5, y: 20, width: 110, height: 90)) - 0.35)
                < 0.01
        )
    }
}
