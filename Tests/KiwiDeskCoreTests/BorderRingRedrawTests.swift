import AppKit
import Testing

@testable import KiwiDeskCore

/// A ring is drawn again only where its drawing changed: a moving
/// window asks for the same one every frame. Each case spoils the
/// stroke's width after a first drawing, so a width put right again
/// says the layers were written.
@Suite("A ring redraws only what changed")
@MainActor
struct BorderRingRedrawTests {
    private static let spoiled: CGFloat = 99
    private static let window = CGRect(
        x: 100,
        y: 80,
        width: 600,
        height: 400
    )

    private static func geometry(
        _ window: CGRect = window,
        width: CGFloat = 4,
        corner: BorderStyle.CornerStyle = .rounded,
        glow: CGFloat = 0,
        sheen: CGFloat = 0
    ) -> BorderGeometry {
        BorderGeometry.compute(
            windowFrame: window,
            width: width,
            cornerStyle: corner,
            systemRadius: 10,
            glowBlur: glow,
            sheen: sheen
        )
    }

    private func spoiledRing(
        hex: String = "#ff0000"
    ) -> BorderRingLayers {
        let ring = BorderRingLayers()
        ring.draw(geometry: Self.geometry(), colorHex: hex, scale: 2)
        #expect(ring.shape.lineWidth == Self.geometry().lineWidth)
        ring.shape.lineWidth = Self.spoiled
        return ring
    }

    private func redraws(
        _ ring: BorderRingLayers,
        _ geometry: BorderGeometry = geometry(),
        hex: String = "#ff0000",
        scale: CGFloat = 2
    ) -> Bool {
        ring.draw(geometry: geometry, colorHex: hex, scale: scale)
        return ring.shape.lineWidth != Self.spoiled
    }

    @Test("a move draws nothing")
    func moveKeepsTheDrawing() {
        let moved = Self.geometry(Self.window.offsetBy(dx: 37, dy: -12))
        #expect(!redraws(spoiledRing(), moved))
    }

    enum Part: CaseIterable {
        case width, height, stroke, corner, glow, sheen
    }

    private func changed(_ part: Part) -> BorderGeometry {
        switch part {
        case .width: Self.geometry(Self.window.insetBy(dx: -1, dy: 0))
        case .height: Self.geometry(Self.window.insetBy(dx: 0, dy: -1))
        case .stroke: Self.geometry(width: 5)
        case .corner: Self.geometry(corner: .square)
        case .glow: Self.geometry(glow: 8)
        case .sheen: Self.geometry(sheen: 0.5)
        }
    }

    @Test("each part of the geometry draws again", arguments: Part.allCases)
    func geometryRedraws(_ part: Part) {
        #expect(redraws(spoiledRing(), changed(part)))
    }

    @Test("a screen of another scale draws again")
    func scaleRedraws() {
        #expect(redraws(spoiledRing(), scale: 1))
    }

    @Test("another colour draws again, and is the one drawn")
    func colourRedraws() {
        let ring = spoiledRing()
        #expect(redraws(ring, hex: "#00ff00"))
        #expect(
            ring.shape.strokeColor == NSColor(kiwiHex: "#00ff00").cgColor
        )
    }

    @Test("an unreadable colour draws again, in the accent")
    func unreadableColourRedraws() {
        let ring = spoiledRing()
        #expect(redraws(ring, hex: "nope"))
        #expect(ring.shape.strokeColor == NSColor(kiwiHex: "nope").cgColor)
    }

    /// The glow and the sheen leave as they came.
    @Test("glow and sheen come off again")
    func effectsComeOff() {
        let ring = BorderRingLayers()
        ring.draw(
            geometry: Self.geometry(glow: 8, sheen: 0.5),
            colorHex: "#ff0000",
            scale: 2
        )
        #expect(ring.shape.mask != nil)
        #expect(!ring.sheen.isHidden)
        ring.draw(geometry: Self.geometry(), colorHex: "#ff0000", scale: 2)
        #expect(ring.shape.mask == nil)
        #expect(ring.sheen.isHidden)
    }
}
