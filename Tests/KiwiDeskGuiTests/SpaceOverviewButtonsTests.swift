import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The window buttons a panel wears (#4528), drawn only.
extension SpaceOverviewSurfaceTests {
    @Test("the buttons stand in the panel's corner, clear of the title")
    func corner() throws {
        let view = view(.init(id: "1", windows: [1], isShown: true))
        let pair = try buttons(view, 1)
        let scale = view.column.geometry.drawnScale
        #expect(!pair.isHidden)
        #expect(pair.contents != nil)
        #expect(abs(pair.frame.minX - 9 * scale) < 0.01)
        #expect(abs(pair.frame.height - 14 * scale) < 0.01)
        let block = try #require(try art(view, 1).sublayers?.first)
        let words = try #require(block.sublayers)
            .map { block.convert($0.frame, to: block.superlayer) }
        #expect(!words.contains { $0.intersects(pair.frame) })
    }

    @Test("the selected panel's are in colour, and go with the selection")
    func coloured() throws {
        let view = view(.init(id: "1", windows: [1, 2], isShown: true))
        func look(_ id: UInt32) throws -> Bool {
            let shown = try #require(
                view.windowLayers[WindowID(id)]?.shownButtons?.picture
            )
            let coloured = CellPlateButtonsPicture(
                scale: view.column.geometry.scale,
                lightInk: view.surface.wantsLightInk,
                isSelected: true
            )
            return shown == coloured
        }
        #expect(view.model.selection?.window == WindowID(1))
        #expect(try look(1) && !look(2))
        view.model.selection?.window = WindowID(2)
        view.draw()
        #expect(try !look(1) && look(2))
    }

    /// A panel of `size` with a long title: its buttons, icon and title.
    private func titled(
        _ size: CGSize
    ) throws -> (pair: CALayer, stand: [CALayer]) {
        let view = view(.init(id: "1", windows: [1], isShown: true))
        let layer = SpaceOverviewWindowLayer()
        layer.draw(
            CGRect(origin: .zero, size: size),
            picture: nil,
            standIn: .init(
                icon: nil,
                title: "A title of many words that takes two whole lines",
                ink: view.surface.ink,
                room: SpaceOverviewRoom(size: size),
                scale: 2
            ),
            look: .init(
                radius: 5,
                fades: false,
                isLifted: false,
                isPlate: false,
                fill: view.surface.fill,
                edge: view.surface.edge,
                edgeWidth: 1,
                buttons: CellPlateButtonsPicture(
                    scale: 0.5,
                    lightInk: true,
                    isSelected: true
                ),
                grow: 1,
                isRaised: false,
                showsPlaceholder: true
            ),
            paint: view.paint
        )
        let parts = try #require(layer.box.sublayers?.first?.sublayers)
        return (parts[1], try #require(parts[0].sublayers))
    }

    /// Too low for two lines, the icon leads the title from the corner.
    @Test("an icon in their corner takes the buttons away")
    func underIcon() throws {
        let (pair, stand) = try titled(CGSize(width: 200, height: 24))
        #expect(stand.allSatisfy { !$0.isHidden })
        #expect(stand[0].frame.minX < 20)
        #expect(pair.isHidden)
    }

    /// The icon stands beside them, the title under them.
    @Test("a wide title takes no buttons away that it does not touch")
    func besideIcon() throws {
        let (pair, stand) = try titled(CGSize(width: 200, height: 100))
        #expect(!pair.isHidden)
        #expect(stand[0].frame.union(stand[1].frame).intersects(pair.frame))
        #expect(!stand.contains { $0.frame.intersects(pair.frame) })
    }

    @Test("a panel with no room for them has none")
    func narrow() throws {
        let view = view(
            .init(id: "1", windows: [1, 2], isShown: true, width: 50)
        )
        #expect(try buttons(view, 1).isHidden)
    }

    /// The desk's plate and the overview's take one colour.
    @Test("the fill and the ink are the desk plate's")
    func deskPlate() throws {
        for hex in ["#14201C66", "#F1F3ED66", "#2F5D8ACC"] {
            let view = view(
                .init(id: "1", windows: [1], isShown: true),
                fill: hex
            )
            let desk = CellPlateView()
            desk.dress(
                title: "",
                image: nil,
                fill: try #require(CellPlateFill(hex: hex))
            )
            #expect(
                try art(view, 1).backgroundColor == desk.layer?.backgroundColor
            )
            #expect(view.surface.wantsLightInk == desk.buttons.lightInk)
        }
    }

    @Test("they shrink with the panel in the hand")
    func lifted() throws {
        let rig = SpaceOverviewRig(
            [[.init(id: "1", windows: [1], isShown: true)]],
            lacksPictures: true
        )
        rig.open()
        rig.rest()
        let view = view(rig)
        let rest = try buttons(view, 1).frame
        let whole = try art(view, 1).bounds.width
        let from = try #require(rig.middle(of: 1))
        _ = rig.model.pickUp(WindowID(1), at: from)
        rig.model.drag(to: CGPoint(x: from.x + 90, y: from.y))
        rig.rest()
        view.draw()
        let share = try art(view, 1).bounds.width / whole
        #expect(share != 1)
        let held = try buttons(view, 1).frame
        #expect(abs(held.width - rest.width * share) < 0.01)
        #expect(abs(held.minX - rest.minX * share) < 0.01)
    }

    @Test("they grow with the Space from one picture")
    func grown() throws {
        let rig = SpaceOverviewRig(
            [[.init(id: "1", windows: [1], isShown: true)]],
            lacksPictures: true
        )
        rig.open()
        rig.rest()
        let view = view(rig)
        let pair = try buttons(view, 1)
        let (rest, picture) = (pair.frame, pair.contents as AnyObject)
        rig.model.columns[0].zoom.jump(to: 0.5)
        view.draw()
        let geometry = rig.model.columns[0].geometry
        let grow = geometry.drawnScale / geometry.scale
        #expect(grow > 1.1)
        #expect(abs(pair.frame.width - rest.width * grow) < 0.01)
        #expect(abs(pair.frame.minX - rest.minX * grow) < 0.01)
        #expect(pair.contents as AnyObject === picture)
    }

    /// Its panel keeps the size it had there.
    @Test("over another screen they keep the scale they came with")
    func overAnotherScreen() throws {
        let rig = SpaceOverviewRig(
            [
                [.init(id: "1", windows: [1], isShown: true)],
                [.init(id: "2", windows: [2], isShown: true)],
            ],
            lacksPictures: true
        )
        rig.open()
        rig.rest()
        let from = try #require(rig.middle(of: 1))
        _ = rig.model.pickUp(WindowID(1), at: from)
        rig.model.drag(to: CGPoint(x: 1400, y: from.y))
        rig.rest()
        let own = try buttons(view(rig), 1).frame
        rig.model.columns[1].zoom.jump(to: 0.5)
        #expect(own.width > 0)
        #expect(try buttons(view(rig, screen: 1), 1).frame == own)
    }

    /// Drawn only: closing a window is not the overview's.
    @Test("a click on them goes to the window, as anywhere on the panel")
    func click() throws {
        let rig = SpaceOverviewRig(
            [[.init(id: "1", windows: [1], isShown: true)]],
            lacksPictures: true
        )
        rig.open()
        rig.rest()
        let view = view(rig)
        let layer = try #require(view.windowLayers[WindowID(1)])
        let pair = try buttons(view, 1).frame
        let point = CGPoint(
            x: layer.box.frame.minX + pair.minX + 2,
            y: layer.box.frame.minY + pair.midY
        )
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(
                NSEvent.mouseEvent(
                    with: type,
                    location: view.convert(point, to: nil),
                    modifierFlags: [],
                    timestamp: 0,
                    windowNumber: 0,
                    context: nil,
                    eventNumber: 0,
                    clickCount: 1,
                    pressure: 1
                )
            )
            type == .leftMouseDown
                ? view.mouseDown(with: event) : view.mouseUp(with: event)
        }
        #expect(rig.picks.map(\.selection.window) == [WindowID(1)])
    }
}
