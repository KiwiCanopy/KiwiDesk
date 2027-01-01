import AppKit
import Testing

@testable import KiwiDeskCore

/// The buttons a small plate in the Space overview wears (#4528).
@Suite("Plate buttons as a picture (#4528)")
@MainActor
struct CellPlateButtonsPictureTests {
    @Test("they stand where the desk's do, at the plate's scale")
    func place() throws {
        let half = try #require(
            CellPlateButtonsPicture(scale: 0.5, lightInk: true)
        )
        let icon = CGRect(x: 50, y: 30, width: 20, height: 20)
        let size = CGSize(width: 116, height: 80)
        #expect(
            half.frame(on: size, clearOf: icon)
                == CGRect(x: 4.5, y: 4.5, width: 18.5, height: 7)
        )
        // The desk's own rule, on the plate as it is there.
        let near = CGRect(x: 24, y: 10, width: 20, height: 20)
        #expect(half.frame(on: size, clearOf: near) == nil)
        #expect(
            half.frame(on: CGSize(width: 27, height: 80), clearOf: .null)
                == nil
        )
    }

    @Test("a plate too small for them has none")
    func small() {
        #expect(CellPlateButtonsPicture(scale: 0.35, lightInk: true) == nil)
        #expect(CellPlateButtonsPicture(scale: 0.36, lightInk: true) != nil)
    }

    @Test("both are drawn, grey and without a symbol")
    func drawn() throws {
        let picture = try #require(
            CellPlateButtonsPicture(scale: 1, lightInk: true)
        )
        let image = picture.image()
        #expect(image.size == CGSize(width: 37, height: 14))
        let made = try #require(
            image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        )
        let pixels = NSBitmapImageRep(cgImage: made)
        let scale = CGFloat(pixels.pixelsWide) / 37
        for x: CGFloat in [7, 30] {
            let colour = try #require(
                pixels.colorAt(x: Int(x * scale), y: Int(7 * scale))
            )
            #expect(colour.alphaComponent > 0.1)
            #expect(colour.saturationComponent < 0.05)
        }
        let between = pixels.colorAt(x: Int(18.5 * scale), y: Int(7 * scale))
        #expect(between?.alphaComponent == 0)
    }
}
