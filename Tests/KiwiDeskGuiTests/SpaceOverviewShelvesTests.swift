import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Each Space's own bars in the overview (#4528).
@Suite("The Space overview's bars (#4528)", .serialized)
@MainActor
struct SpaceOverviewShelvesTests {
    /// A Space's App Bar of one window at `edge`, 40 points deep.
    static func shelf(
        _ space: SpaceID,
        window: UInt32,
        edge: AppBarEdge = .top,
        bounds: CGRect = SpaceOverviewRig.frame(0)
    ) -> SpaceShelf {
        let strip =
            switch edge {
            case .top:
                CGRect(
                    x: bounds.minX,
                    y: bounds.minY,
                    width: bounds.width,
                    height: 40
                )
            case .bottom:
                CGRect(
                    x: bounds.minX,
                    y: bounds.maxY - 40,
                    width: bounds.width,
                    height: 40
                )
            case .left:
                CGRect(
                    x: bounds.minX,
                    y: bounds.minY,
                    width: 40,
                    height: bounds.height
                )
            case .right:
                CGRect(
                    x: bounds.maxX - 40,
                    y: bounds.minY,
                    width: 40,
                    height: bounds.height
                )
            }
        var style = AppBarLook()
        style.edge = edge
        var shelf = KiwiShelf()
        // The plate fills its strip, so a test knows where it is.
        shelf.backgroundFit = .full
        return SpaceShelf(
            bounds: bounds,
            shelves: [
                .init(
                    strip: strip,
                    edge: edge,
                    shelf: shelf,
                    sheen: 0,
                    space: nil,
                    app: AppBarManager.Bar(
                        placement: PlacementID(display: DisplayID(1), area: 0),
                        space: space,
                        items: [
                            .init(
                                id: WindowID(window),
                                text: "Window",
                                icon: nil
                            )
                        ],
                        activeIndex: 0,
                        strip: strip,
                        style: style,
                        capAxis: edge.isHorizontal
                            ? strip.width : strip.height
                    ),
                    divider: nil
                )
            ]
        )
    }

    /// Space 1's App Bar at two edges, so it has two to draw.
    static func both(_ window: UInt32) -> SpaceShelf {
        SpaceShelf(
            bounds: SpaceOverviewRig.frame(0),
            shelves: [AppBarEdge.top, .bottom].flatMap {
                shelf("1", window: window, edge: $0).shelves
            }
        )
    }

    func rig(
        _ spaces: [SpaceOverviewRig.Space],
        edge: AppBarEdge = .top,
        still: Bool = true
    ) -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([spaces], still: still)
        for space in spaces {
            rig.shelves[space.id] = Self.shelf(
                space.id,
                window: space.windows.first ?? 1,
                edge: edge
            )
        }
        rig.open()
        rig.rest()
        while rig.model.readShelf() {}
        return rig
    }

    func view(
        _ rig: SpaceOverviewRig,
        _ mode: SpaceOverviewArt.Mode = .pictures,
        screen: Int = 0
    ) -> SpaceOverviewView {
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[screen],
            art: SpaceOverviewArt(mode: mode),
            look: SpaceBarLook(),
            ringHex: "#FFFFFF",
            showsLine: true
        )
        view.draw()
        return view
    }

    /// The one bar's plate as `view` draws it.
    func plate(
        _ id: SpaceID,
        in view: SpaceOverviewView
    ) throws -> CGRect {
        let box = try #require(view.shelfBoxes[id])
        return try #require(box.plates.first)
            .offsetBy(dx: box.frame.minX, dy: box.frame.minY)
    }

    // MARK: reading

    @Test("one Space's bars are built at a time, the nearest first")
    func oneATime() {
        let rig = SpaceOverviewRig([
            (1...8).map {
                .init(
                    id: SpaceID("\($0)"),
                    windows: [UInt32($0)],
                    isShown: $0 == 1
                )
            }
        ])
        for id in 1...8 {
            let id = SpaceID("\(id)")
            rig.shelves[id] = Self.shelf(id, window: 1)
        }
        rig.open()
        #expect(rig.shelfReads.isEmpty)
        let first = rig.model.readShelf()
        #expect(first)
        #expect(rig.shelfReads == ["1"])
        while rig.model.readShelf() {}
        // Out of view none is built.
        #expect(rig.shelfReads.contains("2"))
        #expect(!rig.shelfReads.contains("8"))
        let read = rig.shelfReads.count
        let again = rig.model.readShelf()
        #expect(!again)
        #expect(rig.shelfReads.count == read)
    }

    @Test("a Space without bars holds up no other")
    func noBars() {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2]),
            ]
        ])
        rig.shelves["2"] = Self.shelf("2", window: 2)
        rig.open()
        let owes = rig.model.readShelf()
        #expect(owes)
        let still = rig.model.readShelf()
        #expect(!still)
        #expect(rig.model.columns[0].spaces[1].bars.shelf != nil)
        #expect(rig.model.columns[0].spaces[0].bars.shelf == nil)
    }

    @Test("they are read again with the desk, not with a selection")
    func readAgain() {
        let rig = rig([.init(id: "1", windows: [1, 2], isShown: true)])
        let read = rig.shelfReads.count
        rig.model.select(WindowID(2), in: 0, of: rig.model.columns[0])
        rig.model.readShelf()
        #expect(rig.shelfReads.count == read)
        rig.model.reload()
        rig.model.readShelf()
        #expect(rig.shelfReads.count == read + 1)
    }

    // MARK: drawing

    @Test("they stand in their Space, under its name")
    func stands() throws {
        let rig = rig([.init(id: "1", windows: [1], isShown: true)])
        let view = view(rig)
        let box = try #require(view.shelfBoxes["1"])
        #expect(box.frame == view.column.geometry.rect(0))
        #expect(!box.isHidden)
        #expect(box.layer?.cornerRadius ?? 0 > 0)
        let plate = try plate("1", in: view)
        #expect(abs(plate.minY - box.frame.minY) <= 0.5)
        #expect(abs(plate.width - box.frame.width) <= 0.5)
        let layers = view.subviews
        let bars = try #require(layers.firstIndex(of: view.shelves))
        let chips = try #require(layers.firstIndex(of: view.chips))
        let air = try #require(layers.firstIndex(of: view.air))
        // A window in flight is over every Space's bars.
        #expect(bars < air && air < chips)
    }

    /// The picture of the desk the overview starts as has its bars, and
    /// they show while the names still wait.
    @Test("at full size they cover the desk's own, before the names")
    func fullSize() throws {
        let rig = rig([.init(id: "1", windows: [1], isShown: true)])
        rig.model.columns[0].zoom.jump(to: 1)
        rig.model.chrome.jump(to: 0)
        let view = view(rig)
        let box = try #require(view.shelfBoxes["1"])
        #expect(box.frame == SpaceOverviewRig.frame(0))
        #expect(box.alphaValue == 1)
        #expect(box.layer?.cornerRadius == 0)
        // Asked here: AppKit clips a layer with round corners by itself.
        #expect(box.layer?.masksToBounds == true)
        let plate = try plate("1", in: view)
        #expect(plate == CGRect(x: 0, y: 0, width: 1000, height: 40))
    }

    @Test("a search leaves a third of them")
    func search() throws {
        let rig = rig([.init(id: "1", windows: [1], isShown: true)])
        rig.model.search("Window")
        rig.rest()
        let view = view(rig)
        let box = try #require(view.shelfBoxes["1"])
        #expect(abs(box.alphaValue - 0.35) < 0.001)
    }

    @Test("one that left takes its bars along")
    func left() {
        let rig = rig([
            .init(id: "1", windows: [1], isShown: true),
            .init(id: "2", windows: [2]),
        ])
        let view = view(rig)
        #expect(view.shelfBoxes.count == 2)
        rig.desk[0].removeLast()
        rig.model.reload()
        view.draw()
        #expect(Set(view.shelfBoxes.keys) == ["1"])
        #expect(view.shelves.subviews.count == 1)
    }

    @Test("panels have an edge round each bar, pictures none")
    func edges() throws {
        let rig = rig([.init(id: "1", windows: [1], isShown: true)])
        for (mode, count) in [
            (SpaceOverviewArt.Mode.panels, 1), (.pictures, 0),
        ] {
            let view = view(rig, mode)
            let box = try #require(view.shelfBoxes["1"])
            #expect(box.outlined == count, "\(mode)")
            // The line stands over whatever bar is at the bottom.
            let shadow = view.line.layer?.shadowOpacity ?? 0
            #expect((shadow > 0) == (mode == .panels))
        }
    }
}
