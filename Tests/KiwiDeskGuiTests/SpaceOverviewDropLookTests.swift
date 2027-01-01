import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What lies over what while windows are held (#4528).
@Suite("The marks of a drop in the Space overview (#4528)", .serialized)
@MainActor
struct SpaceOverviewDropLookTests {
    private func rig(
        _ spaces: [SpaceOverviewRig.Space],
        size: SpaceOverviewSize = SpaceOverviewRig.pairSize
    ) -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([spaces], size: size)
        rig.hasEdges = true
        rig.open()
        rig.rest()
        return rig
    }

    private func view(
        _ rig: SpaceOverviewRig,
        _ mode: SpaceOverviewArt.Mode = .panels
    ) -> SpaceOverviewView {
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: SpaceOverviewArt(mode: mode),
            look: SpaceBarLook(),
            ringHex: "#4A9816",
            showsLine: true
        )
        view.draw()
        return view
    }

    /// Holds `id` over `share` of `target`'s width for `seconds`.
    private func hold(
        _ rig: SpaceOverviewRig,
        _ id: UInt32,
        over target: UInt32,
        _ share: CGFloat,
        _ seconds: Double = 0.3
    ) throws {
        let from = try #require(rig.middle(of: id))
        let (column, index) = try #require(
            rig.model.place(of: WindowID(target))
        )
        let frame = try #require(
            column.spaces[index].window(WindowID(target))?.frame
        )
        let rect = rig.model.global(frame, in: index, of: column)
        #expect(rig.model.pickUp(WindowID(id), at: from))
        // Away from the screen's lower end, where the stack scrolls.
        rig.model.drag(
            to: CGPoint(x: rect.minX + rect.width * share, y: rect.minY + 8)
        )
        for _ in 0..<Int((seconds * 100).rounded()) {
            _ = rig.model.step(0.01)
        }
    }

    /// The layers of the windows, back to front.
    private func order(_ view: SpaceOverviewView) -> [CALayer] {
        view.windows.sublayers ?? []
    }

    /// The owner's question of 2027-01-01: the float stays on top.
    @Test(
        "a held window's line and tint stay below a float over its gap",
        arguments: [SpaceOverviewArt.Mode.panels, .pictures]
    )
    func belowFloat(_ mode: SpaceOverviewArt.Mode) throws {
        let rig = rig([
            .init(id: "1", windows: [1], isShown: true),
            .init(
                id: "2",
                windows: [2, 3],
                floats: [9],
                floatFrame: CGRect(x: 250, y: 200, width: 400, height: 300)
            ),
        ])
        // Long enough to have landed in the gap.
        try hold(rig, 1, over: 2, 0.9, 2)
        let view = view(rig, mode)
        let gap = try #require(view.windowLayers[WindowID(1)])
        let float = try #require(view.windowLayers[WindowID(9)])
        #expect(gap.box.frame.intersects(float.box.frame))
        #expect(!gap.mark.isHidden)
        let look = SpaceOverviewDropMark(view.paint)
        #expect(gap.mark.borderWidth == look.width)
        #expect(gap.mark.borderColor == view.paint.ring)
        #expect(gap.mark.backgroundColor == look.tint)
        #expect(float.mark.isHidden)
        // Part of the window's own layer, which is behind the float.
        var host = gap.mark.superlayer
        while let next = host, next !== gap.box { host = next.superlayer }
        #expect(host === gap.box)
        let places = order(view)
        let own = try #require(places.firstIndex { $0 === gap.box })
        let over = try #require(places.firstIndex { $0 === float.box })
        #expect(own < over)
        // Nor does anything else of the drop lie over the float.
        #expect(view.edge.isHidden)
        #expect(view.edgeFrame.isHidden)
    }

    @Test("an empty old place stays behind a float")
    func slotBelowFloat() throws {
        let rig = rig([
            .init(
                id: "1",
                windows: [1, 2],
                isShown: true,
                floats: [9],
                floatFrame: CGRect(x: 100, y: 100, width: 300, height: 300)
            ),
            .init(id: "2", windows: [3]),
        ])
        try hold(rig, 1, over: 3, 0.95)
        let view = view(rig)
        let slot = try #require(view.slots[WindowID(1)])
        let float = try #require(view.windowLayers[WindowID(9)])
        let places = order(view)
        let own = try #require(places.firstIndex { $0 === slot.box })
        let over = try #require(places.firstIndex { $0 === float.box })
        #expect(own < over)
        #expect(float.box.opacity == 1)
    }

    /// The upper Space reaches past the screen's top, with the middle
    /// of the old place out of sight.
    @Test("a swap's icon and title stand in what is seen of the old place")
    func swapCut() throws {
        let rig = rig(
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2]),
            ],
            size: .byDefault
        )
        let column = rig.model.columns[0]
        column.offset.jump(to: 1)
        let old = column.geometry.rect(0)
        #expect(old.midY < 0)
        #expect(old.maxY > 2 * SpaceOverviewSlotLayer.iconSide)
        let from = CGPoint(x: old.midX, y: old.maxY - 10)
        #expect(rig.model.pickUp(WindowID(1), at: from))
        let to = column.geometry.rect(1)
        rig.model.drag(to: CGPoint(x: to.midX, y: to.midY))
        for _ in 0..<60 { _ = rig.model.step(0.01) }
        let view = view(rig)
        let slot = try #require(view.slots[WindowID(1)])
        #expect(!slot.icon.isHidden)
        #expect(!slot.text.isHidden)
        #expect(slot.icon.frame.width == SpaceOverviewSlotLayer.iconSide)
        let both = slot.icon.frame.union(slot.text.frame)
            .offsetBy(dx: slot.box.frame.minX, dy: slot.box.frame.minY)
        #expect(abs(both.midY - old.maxY / 2) <= 1)
        #expect(both.minY >= 0)
        // The other window wears the same mark, and keeps its place.
        let other = try #require(view.windowLayers[WindowID(2)])
        #expect(!other.mark.isHidden)
        #expect(view.badge.face == .swap)
        #expect(view.handIcons.first?.isHidden == false)
    }

    @Test("little of an old place shows the icon alone, less the line")
    func swapSteps() {
        let slot = SpaceOverviewSlotLayer()
        let paint = SpaceOverviewPaint(
            NSAppearance(named: .aqua) ?? NSApp.effectiveAppearance,
            ring: "#4A9816"
        )
        let whole = CGRect(x: 0, y: 0, width: 300, height: 200)
        func draw(_ height: CGFloat) -> (icon: Bool, text: Bool) {
            slot.draw(
                whole,
                seen: CGRect(x: 0, y: 0, width: 300, height: height),
                radius: 8,
                paint: paint,
                guest: .init(
                    icon: nil,
                    title: "Inbox",
                    ink: paint.ink,
                    scale: 2,
                    mark: .init(paint),
                    opacity: 1
                )
            )
            return (!slot.icon.isHidden, !slot.text.isHidden)
        }
        #expect(draw(200) == (true, true))
        #expect(draw(47) == (true, false))
        #expect(draw(27) == (false, false))
    }

    @Test("the bar stands at the edge the windows go in at, until they do")
    func bar() throws {
        let rig = rig([
            .init(id: "1", windows: [1], isShown: true),
            .init(id: "2", windows: [2, 3]),
        ])
        try hold(rig, 1, over: 2, 0.95, 0.1)
        let view = view(rig)
        let column = rig.model.columns[0]
        let space = column.geometry.rect(1)
        #expect(!view.edge.isHidden)
        #expect(abs(view.edge.frame.midX - space.midX) <= 3)
        #expect(view.edge.frame.width == (view.paint.isStrong ? 7 : 5))
        for _ in 0..<30 { _ = rig.model.step(0.01) }
        view.draw()
        #expect(view.edge.isHidden)
    }

    @Test("the bar of a reversed row stands at the other edge")
    func reversedBar() {
        let window = CGRect(x: 100, y: 100, width: 200, height: 100)
        let space = CGRect(x: 0, y: 0, width: 400, height: 300)
        func middle(_ flow: DropFlow, _ side: NeighborSide) -> CGPoint {
            let bar = SpaceOverviewEdge.bar(
                beside: window,
                flow: flow,
                side: side,
                width: 5,
                within: space
            )
            return CGPoint(x: bar.midX, y: bar.midY)
        }
        let row = DropFlow(horizontal: true)
        #expect(middle(row, .before).x < window.minX)
        #expect(middle(row, .after).x > window.maxX)
        let back = DropFlow(horizontal: true, reversed: true)
        #expect(middle(back, .before).x > window.maxX)
        let stack = DropFlow(horizontal: false)
        #expect(middle(stack, .before).y < window.minY)
        #expect(middle(stack, .after).y > window.maxY)
    }

    @Test(
        "a picture stays while enough of it fills the new shape",
        arguments: [
            (CGSize(width: 400, height: 400), true),
            (CGSize(width: 500, height: 800), true),
            (CGSize(width: 1000, height: 350), false),
            (CGSize(width: 1300, height: 1040), false),
        ]
    )
    func picture(_ place: CGSize, _ keeps: Bool) {
        #expect(
            SpaceOverviewWindowLayer.keepsPicture(
                of: CGSize(width: 1000, height: 800),
                in: place
            ) == keeps
        )
    }

    @Test(
        "the badge's ink stands out from any focus colour",
        arguments: [
            "#4A9816", "#00FF00", "#FF8000", "#FFD60A", "#101010", "#FFFFFF",
            "#0A84FF",
        ]
    )
    func ink(_ hex: String) throws {
        let ink = SpaceOverviewBadge.ink(on: NSColor(kiwiHex: hex))
        let own = ink == .white ? "#FFFFFF" : "#000000"
        #expect(try #require(ColorVision.contrast(own, hex)) >= 3)
    }
}
