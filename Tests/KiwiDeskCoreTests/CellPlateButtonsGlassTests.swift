import AppKit
import Testing

@testable import KiwiDeskCore

/// A cell plate's buttons wear macOS 27's inactive traffic-light
/// look (#3854, owner ruling 2026-12-13): grey glass beads with no
/// symbol at rest, both in their colours with their symbols while
/// the pointer is over the pair, and solid fills under Reduce
/// transparency or Increase Contrast. Read as pixels through the
/// plate's own view at a fixed 2x. Main-actor spend: a few
/// unwindowed renders.
@Suite("Cell plate buttons glass (#3854)", .serialized)
@MainActor
struct CellPlateButtonsGlassTests {
    private typealias RGB = (r: CGFloat, g: CGFloat, b: CGFloat)

    private func plate() -> CellPlateView {
        let view = CellPlateView()
        view.frame = CGRect(x: 0, y: 0, width: 232, height: 160)
        view.dress(
            title: "Liked Songs",
            image: nil,
            fill: NSColor(srgbRed: 0.1, green: 0.1, blue: 0.16, alpha: 1)
        )
        view.layoutSubtreeIfNeeded()
        return view
    }

    /// Pins both display options, runs `body`, lets go.
    private func pinned(
        reduce: Bool,
        contrast: Bool,
        _ body: () throws -> Void
    ) rethrows {
        LiquidGlassGate.override = { reduce }
        LiquidGlassGate.contrastOverride = { contrast }
        defer {
            LiquidGlassGate.override = nil
            LiquidGlassGate.contrastOverride = nil
        }
        try body()
    }

    private func render(_ view: NSView) throws -> NSBitmapImageRep {
        let rep = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(view.bounds.width * 2),
                pixelsHigh: Int(view.bounds.height * 2),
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
        _ point: CGPoint
    ) throws -> RGB {
        let c = try #require(
            rep.colorAt(x: Int(point.x * 2), y: Int(point.y * 2))?
                .usingColorSpace(.sRGB)
        )
        return (c.redComponent, c.greenComponent, c.blueComponent)
    }

    /// Button `index`'s centre on the plate, where both symbols
    /// draw, and the top of its edge, inside the rim.
    private func centre(_ view: CellPlateView, _ index: Int) -> CGPoint {
        let pair = view.buttons.frame
        let r = CellPlateButtons.diameter / 2
        return CGPoint(
            x: pair.minX + CGFloat(index) * CellPlateButtons.pitch + r,
            y: pair.minY + r
        )
    }

    /// Off both symbols: 4 pt above the centre.
    private func face(_ view: CellPlateView, _ index: Int) -> CGPoint {
        let c = centre(view, index)
        return CGPoint(x: c.x, y: c.y - 4)
    }

    private func top(_ view: CellPlateView, _ index: Int) -> CGPoint {
        let c = centre(view, index)
        return CGPoint(x: c.x, y: view.buttons.frame.minY + 0.25)
    }

    private func isGrey(_ c: RGB) -> Bool {
        max(c.r, c.g, c.b) - min(c.r, c.g, c.b) < 0.08
    }

    @Test("at rest the beads draw no symbol; lit, both draw theirs")
    func symbolsOnlyLit() throws {
        try pinned(reduce: false, contrast: false) {
            let view = plate()
            let rest = try render(view)
            for index in 0..<2 {
                let c = try colour(rest, centre(view, index))
                #expect(isGrey(c), "button \(index) at rest: \(c)")
            }
            view.buttons.light(true)
            let lit = try render(view)
            let cross = try colour(lit, centre(view, 0))
            #expect(cross.r < 0.75 && cross.g < 0.2, "cross: \(cross)")
            let bar = try colour(lit, centre(view, 1))
            #expect(
                bar.r < 0.85 && bar.g < 0.45 && bar.b < 0.15,
                "bar: \(bar)"
            )
        }
    }

    @Test("a glass bead's rim catches the light at its top edge")
    func glassRimAtRest() throws {
        try pinned(reduce: false, contrast: false) {
            let view = plate()
            let rep = try render(view)
            let body = try colour(rep, centre(view, 0))
            let rim = try colour(rep, top(view, 0))
            #expect(rim.r > body.r + 0.15, "rim \(rim), body \(body)")
        }
    }

    @Test(
        "reduced transparency or more contrast draws solid beads",
        arguments: [(true, false), (false, true)]
    )
    func solidFallback(reduce: Bool, contrast: Bool) throws {
        var glass: RGB = (0, 0, 0)
        try pinned(reduce: false, contrast: false) {
            let view = plate()
            glass = try colour(render(view), centre(view, 0))
        }
        try pinned(reduce: reduce, contrast: contrast) {
            let view = plate()
            let rep = try render(view)
            let body = try colour(rep, centre(view, 0))
            #expect(isGrey(body), "solid rest: \(body)")
            // Opaque grey: lighter than the see-through glass.
            #expect(body.r > glass.r + 0.05, "solid \(body), \(glass)")
            let edge = try colour(rep, top(view, 0))
            if contrast {
                #expect(edge.r > body.r + 0.15, "outline: \(edge)")
            } else {
                #expect(abs(edge.r - body.r) < 0.05, "flat: \(edge)")
            }
            view.buttons.light(true)
            let lit = try colour(render(view), face(view, 1))
            #expect(lit.r > 0.85 && lit.g > 0.6, "solid lit: \(lit)")
        }
    }

    @Test("the pointer over the pair lights both, and leaving rests both")
    func hoverLightsThePair() throws {
        try pinned(reduce: false, contrast: false) {
            let view = plate()
            let enter = try #require(event(.mouseEntered))
            let exit = try #require(event(.mouseExited))
            view.buttons.mouseEntered(with: enter)
            #expect(view.buttons.lit)
            let rep = try render(view)
            let close = try colour(rep, face(view, 0))
            let minimize = try colour(rep, face(view, 1))
            #expect(close.r > 0.85 && close.g < 0.6, "close: \(close)")
            #expect(
                minimize.g > 0.6 && minimize.b < 0.5,
                "min: \(minimize)"
            )
            view.buttons.mouseExited(with: exit)
            #expect(!view.buttons.lit)
        }
    }

    @Test("a display-options flip redraws a pair in a window only")
    func flipRedraws() throws {
        let view = plate()
        let window = NSWindow(
            contentRect: view.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: true
        )
        window.contentView = view
        // `needsDisplay` cannot tell on an unshown window: count.
        let before = view.buttons.gateFlips
        postFlip()
        #expect(view.buttons.gateFlips == before + 1)
        view.removeFromSuperview()
        postFlip()
        #expect(view.buttons.gateFlips == before + 1)
    }

    private func postFlip() {
        let name = NSWorkspace
            .accessibilityDisplayOptionsDidChangeNotification
        NSWorkspace.shared.notificationCenter.post(
            name: name,
            object: nil
        )
    }

    private func event(_ type: NSEvent.EventType) -> NSEvent? {
        NSEvent.enterExitEvent(
            with: type,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 0,
            trackingNumber: 0,
            userData: nil
        )
    }
}
