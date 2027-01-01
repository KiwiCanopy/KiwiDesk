import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Space overview without window pictures (#4528): a panel per
/// window, with its app's icon and its title.
@Suite("The Space overview's panels (#4528)")
@MainActor
struct SpaceOverviewPanelsTests {
    private func view(
        _ rig: SpaceOverviewRig
    ) -> SpaceOverviewView {
        rig.rest()
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: SpaceOverviewArt(
                mode: rig.model.lacksPictures ? .panels : .pictures,
                readIcon: { _ in nil }
            ),
            look: SpaceBarLook(),
            ringHex: "#FFFFFF",
            showsLine: true
        )
        view.draw()
        return view
    }

    private func rig(
        _ space: SpaceOverviewRig.Space,
        lacksPictures: Bool = true
    ) -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([[space]], lacksPictures: lacksPictures)
        rig.open()
        return rig
    }

    // MARK: drawn

    private func parts(
        _ view: SpaceOverviewView,
        _ id: UInt32
    ) throws -> (icon: CALayer, text: CALayer, art: CALayer) {
        let layer = try #require(view.windowLayers[WindowID(id)])
        let art = try #require(layer.box.sublayers?.first)
        let box = try #require(art.sublayers?.first)
        let both = try #require(box.sublayers)
        return (both[0], both[1], art)
    }

    @Test("a panel has its window's title, a missing picture has none")
    func titles() throws {
        let panel = view(rig(.init(id: "1", windows: [1], isShown: true)))
        #expect(try !parts(panel, 1).text.isHidden)
        #expect(try parts(panel, 1).text.contents != nil)
        #expect(try parts(panel, 1).art.borderWidth == 1)
        #expect(
            try parts(panel, 1).art.backgroundColor == panel.surface.fill
        )
        #expect(try !#require(panel.windowLayers[WindowID(1)]).box.isHidden)
        let late = view(
            rig(
                .init(id: "1", windows: [1], isShown: true),
                lacksPictures: false
            )
        )
        late.art.showsPlaceholders = true
        late.draw()
        #expect(try parts(late, 1).text.isHidden)
        #expect(try parts(late, 1).art.borderWidth == 0.5)
    }

    // MARK: the way to pictures

    @Test("the way to pictures stands beside the line, and only then")
    func entry() throws {
        let rig = rig(.init(id: "1", windows: [1], isShown: true))
        let view = view(rig)
        #expect(!view.entry.isHidden)
        #expect(view.entry.outline != nil)
        #expect(view.line.outline == nil)
        #expect(!view.entry.frame.intersects(view.line.frame))
        #expect(view.bounds.contains(view.entry.frame))
        rig.model.search("Window")
        view.draw()
        #expect(view.entry.isHidden)
        rig.model.search("")
        let plain = self.view(
            self.rig(
                .init(id: "1", windows: [1], isShown: true),
                lacksPictures: false
            )
        )
        #expect(plain.entry.isHidden)
        #expect(!plain.line.isHidden)
    }

    @Test("⌘P and VoiceOver ask for pictures, and only where they lack")
    func asks() throws {
        let space = SpaceOverviewRig.Space(
            id: "1",
            windows: [1],
            isShown: true
        )
        let has = self.rig(space, lacksPictures: false)
        var asks = 0
        has.model.onPictures = { asks += 1 }
        has.model.press(.pictures)
        #expect((asks, has.deadKeys) == (0, 1))
        let rig = self.rig(space)
        rig.model.onPictures = { asks += 1 }
        let view = view(rig)
        rig.model.press(.pictures)
        #expect(asks == 1)
        let last = try #require(
            view.accessibilityChildren()?.last as? SpaceOverviewElement
        )
        #expect(last.accessibilityLabel() == SpaceOverviewText.showPreviews)
        #expect(last.accessibilityPerformPress())
        #expect(asks == 2)
        #expect(rig.picks.isEmpty)
    }

    @Test("P types the pictures' key, by the layout or its place")
    func key() {
        func key(_ code: UInt16, _ character: String?) -> SpaceOverviewKey? {
            .of(
                keyCode: code,
                character: character,
                fresh: .command,
                searching: false
            )
        }
        #expect(key(35, "p") == .pictures)
        #expect(key(15, "p") == .pictures)
        #expect(key(35, "l") == nil)
        #expect(key(35, "з") == .pictures)
        #expect(key(45, "n") == .newSpace)
    }

    @Test("a press on it asks, one slid off it does nothing")
    func press() throws {
        let rig = rig(.init(id: "1", windows: [1], isShown: true))
        var asks = 0
        rig.model.onPictures = { asks += 1 }
        let view = view(rig)
        let on = CGPoint(x: view.entry.frame.midX, y: view.entry.frame.midY)
        let off = CGPoint(x: 5, y: 400)
        view.mouseDown(with: try event(.leftMouseDown, on, on: view))
        view.mouseUp(with: try event(.leftMouseUp, off, on: view))
        #expect(asks == 0)
        view.mouseDown(with: try event(.leftMouseDown, on, on: view))
        view.mouseUp(with: try event(.leftMouseUp, on, on: view))
        #expect(asks == 1)
        #expect(rig.closes == 0)
        #expect(rig.picks.isEmpty)
        // The closed overview still fades under the pointer.
        view.mouseDown(with: try event(.leftMouseDown, on, on: view))
        rig.model.end()
        view.mouseUp(with: try event(.leftMouseUp, on, on: view))
        #expect(asks == 1)
    }

    private func event(
        _ type: NSEvent.EventType,
        _ point: CGPoint,
        on view: NSView
    ) throws -> NSEvent {
        try #require(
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
    }
}
