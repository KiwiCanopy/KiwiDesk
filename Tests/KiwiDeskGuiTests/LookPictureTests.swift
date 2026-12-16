import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Whether a look's wallpaper is light (#3925), and the drawing of a
/// shipped look's own one.
@Suite("Look pictures (#3925)", .serialized)
@MainActor
struct LookPictureTests {
    private static let shipped = LookCatalog.bundled(
        sizes: [CGSize(width: 1512, height: 982)]
    )

    /// `base` with `rect`, in unit shares from the top left, filled
    /// `over` it.
    private static func picture(
        _ base: CGFloat,
        size: CGSize = CGSize(width: 160, height: 100),
        rect: CGRect = .zero,
        over: CGFloat = 0
    ) throws -> CGImage {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil,
                width: Int(size.width),
                height: Int(size.height),
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        )
        func fill(_ grey: CGFloat, _ rect: CGRect) {
            context.setFillColor(
                CGColor(srgbRed: grey, green: grey, blue: grey, alpha: 1)
            )
            context.fill(rect)
        }
        fill(base, CGRect(origin: .zero, size: size))
        fill(
            over,
            CGRect(
                x: rect.minX * size.width,
                y: (1 - rect.maxY) * size.height,
                width: rect.width * size.width,
                height: rect.height * size.height
            )
        )
        return try #require(context.makeImage())
    }

    @Test("a picture is light by where the caption stands on it")
    func lightness() throws {
        #expect(LookPicture(try Self.picture(1), filling: 1.6).isLight)
        #expect(!LookPicture(try Self.picture(0.2), filling: 1.6).isLight)
        // Dark sky over a light shore reads light, and the reverse.
        let sky = CGRect(x: 0, y: 0, width: 1, height: 0.7)
        #expect(
            LookPicture(
                try Self.picture(1, rect: sky, over: 0),
                filling: 1.6
            ).isLight
        )
        #expect(
            !LookPicture(
                try Self.picture(0, rect: sky, over: 1),
                filling: 1.6
            ).isLight
        )
    }

    /// A wide picture on a tall screen shows its middle alone, so the
    /// sides it crops away decide nothing.
    @Test("the cropped sides do not count")
    func cropIsWhatCounts() throws {
        let middle = CGRect(x: 0.45, y: 0, width: 0.1, height: 1)
        let image = try Self.picture(
            0,
            size: CGSize(width: 400, height: 100),
            rect: middle,
            over: 1
        )
        #expect(LookPicture(image, filling: 0.5).isLight)
        #expect(!LookPicture(image, filling: 4).isLight)
    }

    /// The card's ground and ink and the tiles' side windows follow
    /// the picture over the pattern, either way round.
    @Test("a picture's lightness wins over the pattern's")
    func pictureWins() throws {
        let light = LookPicture(try Self.picture(1), filling: 1.6)
        let dark = LookPicture(try Self.picture(0), filling: 1.6)
        for look in Self.shipped {
            let entry = LookPickerEntry(look: look, kind: .bundled)
            #expect(entry.standsOnLight(light))
            #expect(!entry.standsOnLight(dark))
        }
        let saved = LookPickerEntry(look: Self.shipped[0], kind: .saved)
        #expect(saved.standsOnLight(light))
        #expect(!saved.standsOnLight(nil))
    }

    @Test("a tile's side windows read its picture first")
    func sideWindowsFollowThePicture() throws {
        let desk = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/Looks/"
                        + "LookPlate+Desk.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            desk.contains(
                "privatevaronLight:Bool{plate.picture?.isLight"
                    + "??(plate.pattern?.isLight==true)}"
            )
        )
    }

    /// The drawing is the screen's own size, the same bytes each time
    /// — its library name is their hash — and as light as its pattern.
    @Test("a shipped look's drawing fills its screen and repeats")
    func drawingFillsTheScreen() throws {
        let canvas = ScreenCanvas(
            points: CGSize(width: 320, height: 200),
            scale: 2
        )
        for look in Self.shipped {
            guard let pattern = LookPattern(bundled: look) else { continue }
            var settings = TilingSettings()
            look.admitted.apply(to: &settings)
            func file() throws -> Data {
                let page = try #require(
                    LookWallpaperDrawing.draw(look.name, settings, canvas)
                )
                return try #require(
                    WallpaperLibrary.encoded(page: page, on: canvas)
                )
            }
            let bytes = try file()
            #expect(try file() == bytes, "\(look.name)")
            let source = try #require(
                CGImageSourceCreateWithData(bytes as CFData, nil)
            )
            let image = try #require(
                CGImageSourceCreateImageAtIndex(source, 0, nil)
            )
            #expect(image.width == 640 && image.height == 400)
            #expect(
                LookPicture(image, filling: 1.6).isLight == pattern.isLight,
                "\(look.name)"
            )
        }
        #expect(
            LookWallpaperDrawing.draw("Dusk", TilingSettings(), canvas) == nil
        )
    }
}
