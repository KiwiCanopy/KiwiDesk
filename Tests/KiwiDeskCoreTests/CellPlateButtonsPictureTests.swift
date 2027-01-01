import AppKit
import Testing

@testable import KiwiDeskCore

/// The buttons a panel in the Space overview wears (#4528).
@Suite("Window buttons as a picture (#4528)", .serialized)
@MainActor
struct CellPlateButtonsPictureTests {
    private func picture(
        _ scale: CGFloat,
        lightInk: Bool = true,
        isSelected: Bool = false
    ) -> CellPlateButtonsPicture? {
        .init(scale: scale, lightInk: lightInk, isSelected: isSelected)
    }

    @Test("they stand where a desk plate's do, at the panel's scale")
    func place() throws {
        let half = try #require(picture(0.5))
        let icon = CGRect(x: 50, y: 30, width: 20, height: 20)
        #expect(
            half.frame(on: CGSize(width: 116, height: 80), clearOf: [icon])
                == CGRect(x: 4.5, y: 4.5, width: 30, height: 7)
        )
        // The desk's own rule, on the panel as it is there.
        let near = CGRect(x: 36, y: 10, width: 20, height: 20)
        #expect(
            half.frame(
                on: CGSize(width: 116, height: 80),
                clearOf: [icon, near]
            )
                == nil
        )
        func fits(_ width: CGFloat) -> Bool {
            half.frame(
                on: CGSize(width: width, height: 80),
                clearOf: []
            ) != nil
        }
        #expect(fits(39))
        #expect(!fits(38))
    }

    @Test("a panel too small for them has none")
    func small() {
        #expect(picture(0.35) == nil)
        #expect(picture(0.36) != nil)
    }

    /// The middle and the rim's top of each of the three.
    private func colours(
        _ picture: CellPlateButtonsPicture?
    ) throws -> [(middle: NSColor, rim: NSColor)] {
        let image = try #require(picture).image()
        #expect(image.size == CGSize(width: 240, height: 56))
        // At 2x whatever screen the machine has.
        let pixels = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 480,
                pixelsHigh: 112,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        )
        pixels.size = image.size
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(
            bitmapImageRep: pixels
        )
        image.draw(in: CGRect(origin: .zero, size: image.size))
        func at(_ x: CGFloat, _ y: CGFloat) throws -> NSColor {
            try #require(
                pixels.colorAt(x: Int(x * 2), y: Int(y * 2))?
                    .usingColorSpace(.sRGB)
            )
        }
        #expect(try at(74, 28).alphaComponent == 0)
        return try [28, 120, 212].map { (try at($0, 28), try at($0, 0)) }
    }

    private func isNear(_ one: NSColor, _ other: NSColor) -> Bool {
        abs(one.redComponent - other.redComponent) < 0.03
            && abs(one.greenComponent - other.greenComponent) < 0.03
            && abs(one.blueComponent - other.blueComponent) < 0.03
            && abs(one.alphaComponent - other.alphaComponent) < 0.03
    }

    @Test("the selected panel's are red, yellow and green")
    func selected() throws {
        let drawn = try colours(picture(4, isSelected: true))
        let wanted = [
            CellPlateButtonFace.colour(.close),
            CellPlateButtonFace.colour(.minimize),
            CellPlateButtonsPicture.zoom,
        ]
        // By hue: a picture comes back in the screen's own colours.
        for (one, want) in zip(drawn, wanted) {
            let by = abs(one.middle.hueComponent - want.hueComponent)
            #expect(min(by, 1 - by) < 0.06, "\(one.middle)")
            #expect(one.middle.saturationComponent > 0.4)
            #expect(one.middle.alphaComponent > 0.95)
        }
    }

    @Test(
        "the others' are one grey of the fill's ink",
        arguments: [true, false]
    )
    func others(lightInk: Bool) throws {
        let ink: NSColor = lightInk ? .white : .black
        let want = try #require(
            ink.withAlphaComponent(0.4).usingColorSpace(.sRGB)
        )
        for one in try colours(picture(4, lightInk: lightInk)) {
            #expect(isNear(one.middle, want), "\(one.middle)")
        }
    }

    @Test("Increase Contrast rings every one in the full ink")
    func outlined() throws {
        try LiquidGlassGate.pinning(contrast: true) {
            for isSelected in [true, false] {
                let drawn = try colours(picture(4, isSelected: isSelected))
                for one in drawn {
                    // White has the blue none of the three has.
                    #expect(one.rim.blueComponent > 0.7)
                    #expect(one.rim.alphaComponent > 0.7)
                }
            }
        }
        #expect(picture(4) != picture(4, isSelected: true))
        try LiquidGlassGate.pinning(contrast: false) {
            for one in try colours(picture(4)) {
                #expect(one.rim.alphaComponent < 0.5)
            }
        }
    }
}
