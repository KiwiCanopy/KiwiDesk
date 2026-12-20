import CoreGraphics
import Foundation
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

    /// Kiwi 11's drawing lies at the limit and went dark when measured,
    /// also as the wallpaper of its copy.
    @Test("a shipped look's drawing keeps its ink as a wallpaper")
    func drawnWallpaperKeepsItsInk() async throws {
        let folder =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-shade-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = WallpaperLibrary(configDirectory: folder)
        var cards: [LookPickerEntry] = []
        // The measured mean would answer the other way round.
        for (look, level) in [("Kiwi 11", 0.9), ("KiwiOS 09", 0.2)] {
            let image = try LookCaptionShadeTests.picture(
                LookCaptionShadeTests.grey(level)
            )
            let data = try #require(WallpaperLibrary.encoded(image))
            var copy = LookPickerGroundTests.shipped[0]
            copy.name = look + " 2"
            copy.wallpaper = .drawn(look: look, [1: try library.add(data)])
            cards.append(LookPickerEntry(look: copy, kind: .saved))
        }
        let pictures = LookPickerPictures(
            library: library,
            maxPixels: 1440,
            seat: LookCaptionShadeTests.seat,
            pick: { $0.name(forScreen: 1) }
        )
        let settings = TilingSettings()
        pictures.prepare(cards, over: settings)
        for card in cards {
            let drawn = await pollUntil {
                pictures.picture(of: card, over: settings) != nil
            }
            #expect(drawn, "\(card.look.name) was never drawn")
        }
        let light = cards.map {
            pictures.picture(of: $0, over: settings)?.caption?.onLight
        }
        #expect(light == [false, true])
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
        let settings = TilingSettings()
        let light = LookPicture(try Self.picture(1), filling: 1.6)
        let dark = LookPicture(try Self.picture(0), filling: 1.6)
        for look in Self.shipped {
            let entry = LookPickerEntry(look: look, kind: .bundled)
            #expect(entry.standsOnLight(light, over: settings))
            #expect(!entry.standsOnLight(dark, over: settings))
        }
        let saved = LookPickerEntry(look: Self.shipped[0], kind: .saved)
        #expect(saved.standsOnLight(light, over: settings))
        #expect(!saved.standsOnLight(nil, over: settings))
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

    /// How far a drawing's measured mean may stray past `lightest`
    /// toward the wrong ink: a slice on the line flips with the canvas
    /// (#3927), while an authored answer that is plainly wrong lies
    /// well beyond it.
    private static let lineMargin = 0.03

    private static func agrees(_ mean: Double, light: Bool) -> Bool {
        (mean > LookPicture.lightest) == light
            || abs(mean - LookPicture.lightest) <= lineMargin
    }

    /// A drawing near the line passes, one plainly on the wrong side
    /// does not.
    @Test("a drawing's mean agrees with its ink or sits on the line")
    func meanAgreesOrSitsOnTheLine() {
        #expect(Self.agrees(0.301, light: false))
        #expect(Self.agrees(0.29, light: true))
        #expect(!Self.agrees(0.45, light: false))
        #expect(!Self.agrees(0.1, light: true))
    }

    /// A tile showing a shipped drawing takes the drawing's own ink,
    /// whatever its pixels measure; any other picture is measured.
    @Test("a shipped drawing's tile keeps its authored ink")
    func drawingKeepsItsInk() throws {
        let image = try Self.picture(1)
        let measured = LookPicture(image, filling: 1.6)
        #expect(measured.isLight)
        let dark = LookWallpaper.drawn(look: "Kiwi 11", [1: "a"])
        let light = LookWallpaper.drawn(look: "KiwiOS 09", [1: "a"])
        #expect(!measured.authored(dark).isLight)
        #expect(measured.authored(light).isLight)
        #expect(measured.authored(.all("a")).isLight)
        #expect(
            !LookPicture(try Self.picture(0), filling: 1.6)
                .authored(.drawn(look: "Dusk", [1: "a"])).isLight
        )
        let tile = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/Looks/"
                        + "LookTile.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(tile.contains(".authored(wallpaper)"))
    }

    /// The drawing is the screen's own size, the same bytes each time
    /// — its library name is their hash — and as light as its pattern.
    /// In strips it is the picture one fill gives: Core Graphics
    /// rounds a gradient by the area it fills, 25 levels at most on a
    /// 6K Pill, while a row left out is black. 64,000 pixels is a
    /// quarter of this canvas.
    @Test("a shipped look's drawing fills its screen and repeats")
    func drawingFillsTheScreen() async throws {
        let canvas = ScreenCanvas(
            points: CGSize(width: 320, height: 200),
            scale: 2
        )
        for look in Self.shipped {
            guard let pattern = LookPattern(bundled: look) else { continue }
            var settings = TilingSettings()
            look.admitted.apply(to: &settings)
            let image = try #require(
                await LookWallpaperDrawing.draw(look.name, settings, canvas)
            )
            #expect(image.width == 640 && image.height == 400)
            let strips = try await Self.strips(look.name, settings, canvas)
            let again = try await Self.strips(look.name, settings, canvas)
            let bytes = try #require(WallpaperLibrary.encoded(strips))
            #expect(bytes == WallpaperLibrary.encoded(again), "\(look.name)")
            let worst = try Self.worstDifference(image, strips)
            #expect(worst <= 32, "\(look.name)")
            let drawn = LookWallpaper.drawn(look: look.name, [1: "a"])
            #expect(
                LookPicture(image, filling: 1.6).authored(drawn).isLight
                    == pattern.isLight,
                "\(look.name)"
            )
            let mean = try #require(
                LookPicture.luminance(image, filling: 1.6)
            )
            #expect(
                Self.agrees(mean, light: pattern.isLight),
                "\(look.name) \(mean)"
            )
        }
        let stranger = await LookWallpaperDrawing.draw(
            "Dusk",
            TilingSettings(),
            canvas
        )
        #expect(stranger == nil)
    }

    /// What the strips are for: a key's work runs between two, and a
    /// look worn meanwhile stops the rest.
    @Test("a drawing lets other work in and stops when cancelled")
    func drawingYields() async {
        let canvas = ScreenCanvas(
            points: CGSize(width: 320, height: 200),
            scale: 2
        )
        var done = false
        let drawing = Task { @MainActor in
            let image = await LookWallpaperDrawing.draw(
                "Glass",
                TilingSettings(),
                canvas,
                strip: 6_400
            )
            done = true
            return image
        }
        let key = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(5))
            return done
        }
        #expect(await key.value == false)
        drawing.cancel()
        #expect(await drawing.value == nil)
    }

    private static func strips(
        _ look: String,
        _ settings: TilingSettings,
        _ canvas: ScreenCanvas
    ) async throws -> CGImage {
        try #require(
            await LookWallpaperDrawing.draw(
                look,
                settings,
                canvas,
                strip: 64_000
            )
        )
    }

    private static func worstDifference(
        _ one: CGImage,
        _ other: CGImage
    ) throws -> Int {
        let a = try #require(one.dataProvider?.data as Data?)
        let b = try #require(other.dataProvider?.data as Data?)
        try #require(a.count == b.count)
        return zip(a, b).map { abs(Int($0) - Int($1)) }.max() ?? 0
    }
}
