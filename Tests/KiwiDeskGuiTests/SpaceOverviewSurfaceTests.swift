import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What a window without a picture is drawn on (#4528): the desk's
/// cell plate, its Fill, ink, edge and buttons.
@Suite("The Space overview's plates (#4528)")
@MainActor
struct SpaceOverviewSurfaceTests {
    func view(
        _ space: SpaceOverviewRig.Space,
        fill: String = "#14201CE6",
        lacksPictures: Bool = true
    ) -> SpaceOverviewView {
        let rig = SpaceOverviewRig([[space]], lacksPictures: lacksPictures)
        rig.open()
        rig.rest()
        return view(rig, fill: fill)
    }

    func view(
        _ rig: SpaceOverviewRig,
        fill: String = "#14201CE6",
        screen: Int = 0
    ) -> SpaceOverviewView {
        var look = SpaceBarLook()
        look.shelf.fillColor = fill
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[screen],
            art: SpaceOverviewArt(
                mode: rig.model.lacksPictures ? .panels : .pictures,
                readIcon: { _ in nil }
            ),
            look: look,
            ringHex: "#FFFFFF",
            showsLine: true
        )
        view.art.showsPlaceholders = true
        view.draw()
        return view
    }

    func art(
        _ view: SpaceOverviewView,
        _ id: UInt32
    ) throws -> CALayer {
        let layer = try #require(view.windowLayers[WindowID(id)])
        return try #require(layer.box.sublayers?.first)
    }

    func buttons(
        _ view: SpaceOverviewView,
        _ id: UInt32
    ) throws -> CALayer {
        try #require(try art(view, id).sublayers)[1]
    }

    func title(
        _ view: SpaceOverviewView,
        _ id: UInt32
    ) throws -> CALayer {
        let block = try #require(art(view, id).sublayers?.first)
        return try #require(block.sublayers)[1]
    }

    func colour(_ colour: CGColor?) throws -> NSColor {
        let colour = try #require(colour.flatMap(NSColor.init(cgColor:)))
        return try #require(colour.usingColorSpace(.sRGB))
    }

    private static func hex(_ colour: NSColor) -> String {
        let parts = [
            colour.redComponent, colour.greenComponent, colour.blueComponent,
        ]
        return parts.reduce("#") {
            $0 + String(format: "%02X", Int(($1 * 255).rounded()))
        }
    }

    // MARK: the Fill

    @Test("a panel wears the shelf's Fill, solid, and its ink")
    func fill() throws {
        for (fill, white) in [("#14201C66", 1.0), ("#F1F3ED66", 0)] {
            let view = view(
                .init(id: "1", windows: [1], isShown: true),
                fill: fill
            )
            let panel = try art(view, 1)
            let ground = try colour(panel.backgroundColor)
            #expect(ground.alphaComponent == 1)
            #expect(Self.hex(ground) == String(fill.prefix(7)))
            #expect(try colour(view.surface.ink).redComponent == white)
            // Seen on a panel of the same Fill beneath.
            let edge = try colour(panel.borderColor)
            #expect(abs(edge.redComponent - white) < 0.01)
            #expect(edge.alphaComponent >= 0.45)
        }
    }

    @Test("without a colour in the Fill it wears the overview's own")
    func noColour() {
        let view = view(
            .init(id: "1", windows: [1], isShown: true),
            fill: "#00000000"
        )
        #expect(view.surface.fill == view.paint.panel)
        #expect(view.surface.ink == view.paint.ink)
    }

    @Test("a cell plate and a panel look the same, a late picture not")
    func plates() throws {
        let desk = SpaceOverviewRig.Space(
            id: "1",
            windows: [1, 2],
            isShown: true,
            plated: [2]
        )
        let panels = view(desk)
        let pictures = view(desk, lacksPictures: false)
        let plate = try art(pictures, 2)
        for panel in try [art(panels, 1), art(panels, 2)] {
            #expect(panel.backgroundColor == plate.backgroundColor)
            #expect(panel.borderColor == plate.borderColor)
            #expect(panel.borderWidth == plate.borderWidth)
        }
        #expect(
            try art(pictures, 1).backgroundColor == pictures.paint.ground
        )
        #expect(try buttons(pictures, 1).isHidden)
        #expect(try !buttons(pictures, 2).isHidden)
        #expect(try title(pictures, 1).isHidden)
        #expect(try !title(pictures, 2).isHidden)
    }

    @Test("another Fill reaches the panels of an open overview")
    func live() throws {
        let view = view(.init(id: "1", windows: [1], isShown: true))
        view.look.shelf.fillColor = "#F1F3ED"
        let ground = try colour(art(view, 1).backgroundColor)
        #expect(Self.hex(ground) == "#F1F3ED")
    }

    @Test("Increase Contrast reaches an open overview's edges")
    func contrast() throws {
        try LiquidGlassGate.pinning(contrast: false) {
            let view = view(.init(id: "1", windows: [1], isShown: true))
            let window = NSWindow(
                contentRect: view.frame,
                styleMask: .borderless,
                backing: .buffered,
                defer: true
            )
            window.isReleasedWhenClosed = false
            window.contentView = view
            #expect(try colour(art(view, 1).borderColor).alphaComponent < 1)
            try LiquidGlassGate.pinning(contrast: true) {
                NSWorkspace.shared.notificationCenter.post(
                    name: NSWorkspace
                        .accessibilityDisplayOptionsDidChangeNotification,
                    object: nil
                )
                let edge = try colour(art(view, 1).borderColor)
                #expect(edge.alphaComponent == 1)
            }
        }
    }

    @Test("a floating panel casts a soft shadow, a tiled one none")
    func shadow() throws {
        let desk = SpaceOverviewRig.Space(
            id: "1",
            windows: [1],
            isShown: true,
            floats: [2]
        )
        func shadow(_ view: SpaceOverviewView, _ id: UInt32) -> Float? {
            view.windowLayers[WindowID(id)]?.box.shadowOpacity
        }
        let panels = view(desk)
        #expect(shadow(panels, 1) == 0)
        #expect(shadow(panels, 2) == 0.4)
        #expect(shadow(view(desk, lacksPictures: false), 2) == 0)
    }

    @Test("a count on a panel is outlined, on a picture not")
    func countEdge() {
        let desk = SpaceOverviewRig.Space(
            id: "1",
            windows: [1],
            isShown: true,
            hidden: [2]
        )
        let panels = view(desk)
        #expect(panels.counts.count == 1)
        #expect(
            panels.counts.values.first?.outline
                == .init(panels.surface.edge)
        )
        let pictures = view(desk, lacksPictures: false)
        #expect(pictures.counts.count == 1)
        #expect(pictures.counts.values.first?.outline == nil)
        var plated = desk
        plated.windows = [1, 3]
        plated.plated = [3]
        let plate = view(plated, lacksPictures: false)
        #expect(plate.counts.values.first?.outline != nil)
    }

    /// The top Space's name stays on the screen, over its windows.
    @Test("a name on a panel is outlined, in its gap or on a picture not")
    func nameEdge() throws {
        func desk(_ lacksPictures: Bool) throws -> SpaceOverviewView {
            let rig = SpaceOverviewRig(
                [
                    (1...3).map {
                        .init(
                            id: SpaceID("\($0)"),
                            windows: [UInt32($0)],
                            isShown: $0 == 2
                        )
                    }
                ],
                lacksPictures: lacksPictures
            )
            rig.open()
            rig.rest()
            let view = view(rig)
            let column = view.column
            column.areas["1"] = DesktopOverview.Area(
                key: ScreenAreaKey(fingerprint: "A:1x1"),
                name: "Left",
                position: nil,
                isHere: true,
                lines: 0..<1
            )
            // Its gap has scrolled off, its windows have not.
            column.offset.jump(to: 0.5)
            view.draw()
            let window = column.geometry.rect(
                try #require(column.spaces[0].drawn[WindowID(1)]),
                in: 0,
                pan: 0
            )
            let first = try #require(view.names["1"])
            #expect(first.frame.intersects(window))
            #expect(!first.isHidden)
            return view
        }
        let panels = try desk(true)
        #expect(panels.names["1"]?.outline == .init(panels.surface.edge))
        #expect(panels.areaNames["1"]?.outline == .init(panels.surface.edge))
        #expect(panels.names["2"]?.isHidden == false)
        #expect(panels.names["2"]?.outline == nil)
        let pictures = try desk(false)
        #expect(pictures.names["1"]?.outline == nil)
        #expect(pictures.areaNames["1"]?.outline == nil)
    }
}
