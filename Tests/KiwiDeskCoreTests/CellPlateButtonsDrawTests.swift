import AppKit
import Testing

@testable import KiwiDeskCore

/// A cell plate draws its window's close and minimize buttons
/// (#3854, ruling 2026-12-11): grey at rest, in their colours with
/// the pointer on them, and gone from a plate too small for them.
/// Read as pixels through the plate's own view, rendered at a fixed
/// 2x, so a CI runner's 1x draws the same. Main-actor spend: a few
/// unwindowed renders.
@Suite("Cell plate buttons draw (#3854)", .serialized)
@MainActor
struct CellPlateButtonsDrawTests {
    private let dark = NSColor(
        srgbRed: 0.1,
        green: 0.1,
        blue: 0.16,
        alpha: 1
    )
    private let light = NSColor(
        srgbRed: 0.92,
        green: 0.92,
        blue: 0.93,
        alpha: 1
    )

    private func plate(_ size: CGSize, fill: NSColor) -> CellPlateView {
        let view = CellPlateView()
        view.frame = CGRect(origin: .zero, size: size)
        view.dress(title: "Liked Songs", image: nil, fill: fill)
        view.layoutSubtreeIfNeeded()
        return view
    }

    private func render(_ view: NSView) throws -> NSBitmapImageRep {
        let scale: CGFloat = 2
        let rep = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(view.bounds.width * scale),
                pixelsHigh: Int(view.bounds.height * scale),
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        )
        rep.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep
    }

    /// The colour at a point, in the view's points, y down.
    private func colour(
        _ rep: NSBitmapImageRep,
        at point: CGPoint
    ) throws -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        let c = try #require(
            rep.colorAt(x: Int(point.x * 2), y: Int(point.y * 2))?
                .usingColorSpace(.sRGB)
        )
        return (c.redComponent, c.greenComponent, c.blueComponent)
    }

    /// A button's centre on the plate, in points. Off its symbol's
    /// strokes: a third of the radius up and left of the centre
    /// misses both the cross and the bar.
    private func centre(_ view: CellPlateView, _ index: Int) -> CGPoint {
        let pair = view.buttons.frame
        let r = CellPlateButtons.diameter / 2
        return CGPoint(
            x: pair.minX + CGFloat(index) * CellPlateButtons.pitch
                + r - 2,
            y: pair.minY + r - 4
        )
    }

    /// Inside the left of button `index`'s rim, level with its
    /// centre: what outlines a glass bead on a light fill.
    private func side(_ view: CellPlateView, _ index: Int) -> CGPoint {
        let pair = view.buttons.frame
        return CGPoint(
            x: pair.minX + CGFloat(index) * CellPlateButtons.pitch + 0.4,
            y: pair.minY + CellPlateButtons.diameter / 2
        )
    }

    private func isGrey(_ c: (r: CGFloat, g: CGFloat, b: CGFloat)) -> Bool {
        max(c.r, c.g, c.b) - min(c.r, c.g, c.b) < 0.06
    }

    @Test(
        "the buttons rest grey and light up in their colours",
        arguments: [true, false]
    )
    func greyThenColour(darkFill: Bool) throws {
        LiquidGlassGate.override = { false }
        LiquidGlassGate.contrastOverride = { false }
        defer {
            LiquidGlassGate.override = nil
            LiquidGlassGate.contrastOverride = nil
        }
        let view = plate(
            CGSize(width: 232, height: 160),
            fill: darkFill ? dark : light
        )
        #expect(!view.buttons.isHidden)
        let fill = try colour(render(view), at: CGPoint(x: 116, y: 30))
        let rest = try render(view)
        for index in 0..<2 {
            let c = try colour(rest, at: centre(view, index))
            #expect(isGrey(c), "button \(index) at rest: \(c)")
            // Grey, yet drawn: its body or its rim is not the fill.
            let edge = try colour(rest, at: side(view, index))
            let shown = max(abs(c.r - fill.r), abs(edge.r - fill.r))
            #expect(shown > 0.05, "button \(index) drawn")
        }
        view.buttons.light(true)
        let lit = try render(view)
        let close = try colour(lit, at: centre(view, 0))
        #expect(close.r > 0.85 && close.g < 0.5, "close lit: \(close)")
        let minimize = try colour(lit, at: centre(view, 1))
        #expect(
            minimize.r > 0.85 && minimize.g > 0.6 && minimize.b < 0.4,
            "minimize lit: \(minimize)"
        )
        // No third button: a zoom slot stays the fill.
        let zoom = try colour(lit, at: centre(view, 2))
        #expect(abs(zoom.r - fill.r) < 0.02, "no zoom: \(zoom)")
    }

    @Test("a held button draws darker than its lit neighbour's rest")
    func heldDarkens() throws {
        let view = plate(CGSize(width: 232, height: 160), fill: dark)
        view.buttons.light(true)
        let lit = try colour(render(view), at: centre(view, 0))
        view.buttons.hold(.close)
        let rep = try render(view)
        let held = try colour(rep, at: centre(view, 0))
        #expect(held.r < lit.r - 0.1, "held \(held), lit \(lit)")
        // Only the button held: minimize keeps its colour.
        let minimize = try colour(rep, at: centre(view, 1))
        #expect(minimize.r > 0.85, "minimize: \(minimize)")
    }

    @Test("a plate too small for the buttons draws none")
    func smallPlateHides() throws {
        let view = plate(CGSize(width: 50, height: 160), fill: dark)
        #expect(view.buttons.isHidden)
        view.buttons.light(true)
        let rep = try render(view)
        let fill = try colour(rep, at: CGPoint(x: 25, y: 150))
        let corner = try colour(rep, at: CGPoint(x: 14, y: 14))
        #expect(abs(corner.r - fill.r) < 0.02, "corner: \(corner)")
    }
}
