import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What keeps clear of a bar, and what a press on one does.
extension SpaceOverviewShelvesTests {
    // MARK: clearance

    @Test(
        "a \"+n\" stands beside a bar, never on it",
        arguments: [LayoutMode.monocle, .bsp]
    )
    func countClear(mode: LayoutMode) throws {
        let edge: AppBarEdge = mode == .monocle ? .top : .right
        let rig = rig(
            [
                .init(
                    id: "1",
                    windows: [1],
                    isShown: true,
                    mode: mode,
                    hidden: [2, 3]
                )
            ],
            edge: edge
        )
        let view = view(rig)
        let mark = try #require(view.counts.values.first)
        let plate = try plate("1", in: view)
        #expect(!mark.isHidden)
        #expect(!mark.frame.insetBy(dx: 0.5, dy: 0.5).intersects(plate))
        // Where its window's title keeps clear of it, too.
        let rest = try #require(view.countRests["1"]?.first)
        let area = view.column.geometry.rect(0)
        let own = plate.offsetBy(dx: -area.minX, dy: -area.minY)
        #expect(!rest.insetBy(dx: 0.5, dy: 0.5).intersects(own))
    }

    /// The bar stands still while the fingers move the row.
    @Test("a \"+n\" that goes with its window stops at a bar")
    func countStops() throws {
        let rig = rig(
            [
                .init(
                    id: "1",
                    windows: [1],
                    isShown: true,
                    mode: .monocle,
                    hidden: [2, 3],
                    fullScreen: [9]
                )
            ],
            edge: .left
        )
        // The shown window's middle, at 500, comes to the bar.
        rig.model.columns[0].spaces[0].pan.jump(to: 480)
        let view = view(rig)
        let mark = try #require(view.counts.values.first)
        let plate = try plate("1", in: view)
        #expect(!mark.isHidden)
        #expect(!mark.frame.insetBy(dx: 0.5, dy: 0.5).intersects(plate))
    }

    @Test(
        "icon, title and \"+n\" stand clear of a bar on every screen",
        arguments: [AppBarEdge.left, .right, .top, .bottom]
    )
    func everyScreen(_ edge: AppBarEdge) throws {
        let rig = SpaceOverviewRig(
            [1, 2].map { id in
                [
                    .init(
                        id: SpaceID("\(id)"),
                        windows: [id],
                        isShown: true,
                        mode: .monocle,
                        hidden: [id + 10]
                    )
                ]
            },
            lacksPictures: true
        )
        for screen in 0..<2 {
            rig.shelves[SpaceID("\(screen + 1)")] = Self.shelf(
                SpaceID("\(screen + 1)"),
                window: UInt32(screen + 1),
                edge: edge,
                bounds: SpaceOverviewRig.frame(screen)
            )
        }
        rig.open()
        rig.rest()
        while rig.model.readShelf() {}
        let both = try (0..<2).map { screen in
            let id = SpaceID("\(screen + 1)")
            let view = view(rig, .panels, screen: screen)
            let space = view.column.spaces[0]
            let geometry = view.column.geometry
            let open = geometry.local(space.region, pan: 0)
            #expect(open != geometry.local(space.area, pan: 0))
            let rest = try #require(view.countRests[id]?.first)
            #expect(open.insetBy(dx: -0.5, dy: -0.5).contains(rest))
            let room = try #require(view.room(of: 0, in: space, 0, geometry))
            #expect(open.insetBy(dx: -1, dy: -1).contains(room.free))
            return (rest, room)
        }
        #expect(both[0].0 == both[1].0)
        #expect(both[0].1 == both[1].1)
    }

    @Test("a full-screen window slid in has no bar over it")
    func fullScreenClear() throws {
        let rig = rig([
            .init(id: "1", windows: [1], isShown: true, fullScreen: [9])
        ])
        let whole = try #require(view(rig).shelfBoxes["1"]).frame
        rig.model.select(WindowID(9), in: 0, of: rig.model.columns[0])
        rig.rest()
        let view = view(rig)
        let space = view.column.spaces[0]
        let own = view.column.geometry.rect(
            try #require(space.drawn[WindowID(9)]),
            in: 0,
            pan: space.pan.x
        )
        let box = try #require(view.shelfBoxes["1"])
        #expect(own.minX < whole.maxX)
        #expect(box.frame.maxX <= own.minX + 0.5)
        // Cut, not squeezed.
        #expect(
            abs(try #require(box.plates.first).width - whole.width) < 0.5
        )
        let on = CGPoint(
            x: max(own.minX, 0) + 20,
            y: view.column.geometry.rect(0).minY + 5
        )
        #expect(view.hit(on)?.window == WindowID(9))
    }

    @Test(
        "a name over its own Space stands beside a bar",
        arguments: [AppBarEdge.left, .top]
    )
    func nameClear(_ edge: AppBarEdge) throws {
        let rig = rig(
            [.init(id: "1", windows: [1], isShown: true)],
            edge: edge
        )
        rig.model.columns[0].zoom.jump(to: 1)
        let over = view(rig)
        let name = try #require(over.names["1"])
        let bar = try plate("1", in: over)
        #expect(!name.frame.insetBy(dx: 0.5, dy: 0.5).intersects(bar))
        rig.model.columns[0].zoom.jump(to: 0)
        let above = view(rig)
        let high = try #require(above.names["1"])
        let space = above.column.geometry.rect(0)
        #expect(high.frame.maxY < space.minY)
        #expect(abs(high.frame.minX - space.minX) <= 0.5)
    }

    /// On its way down over the bar, and nowhere else over a picture.
    @Test(
        "a name that lies on a bar is outlined",
        arguments: [SpaceOverviewArt.Mode.pictures, .panels]
    )
    func nameOnBar(_ mode: SpaceOverviewArt.Mode) throws {
        let rig = rig([.init(id: "1", windows: [1], isShown: true)])
        var seen = (on: 0, off: 0)
        for step in 0...40 {
            rig.model.columns[0].zoom.jump(to: Double(step) / 40)
            let view = view(rig, mode)
            let name = try #require(view.names["1"])
            let bar = try plate("1", in: view)
            let cut = name.frame.intersection(bar)
            guard cut.isEmpty || cut.height > 1 else { continue }
            if cut.isEmpty {
                seen.off += 1
                guard mode == .pictures else { continue }
                #expect(name.outline == nil, "at step \(step)")
            } else {
                seen.on += 1
                #expect(name.outline != nil, "at step \(step)")
            }
        }
        #expect(seen.on > 0 && seen.off > 0, "\(seen)")
    }

    // MARK: the pointer

    @Test("a press on a bar is one beside the windows")
    func press() throws {
        let rig = rig([.init(id: "1", windows: [1], isShown: true)])
        let view = view(rig)
        let plate = try plate("1", in: view)
        let on = CGPoint(x: plate.midX, y: plate.midY)
        #expect(view.column.hit(on)?.window == WindowID(1))
        let hit = try #require(view.hit(on))
        #expect(hit.space == 0)
        #expect(hit.window == nil)
        let below = CGPoint(x: plate.midX, y: plate.maxY + 5)
        #expect(view.hit(below)?.window == WindowID(1))
        let box = try #require(view.shelfBoxes["1"])
        #expect(box.hitTest(on) == nil)
    }
}
