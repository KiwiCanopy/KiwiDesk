import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The look picker's one shade behind its text (#3976): every backdrop
/// reads, a readable one is left alone, and the shade keeps the
/// picture's own hue. Contrast is read from the drawn pixels.
///
/// Main-actor spend: about 9 s alone (2026-12-30): each look has its
/// own colours behind the words, so all are drawn, live and smooth.
@Suite("Look caption shade (#3976)")
@MainActor
struct LookCaptionShadeTests {
    static let geometry = LookPickerGeometry(
        screen: CGSize(width: 1440, height: 900),
        menuBar: 33
    )
    static let seat = LookCaptionSeat(geometry, hasButton: false)

    /// `LookRingProbe.hex` misreads a picture without an alpha channel.
    private struct Pixels {
        private let context: CGContext
        private let bytes: UnsafeMutablePointer<UInt8>

        init(_ image: CGImage) throws {
            let size = CGSize(width: image.width, height: image.height)
            context = try #require(
                LookWallpaperDrawing.bitmap(
                    ScreenCanvas(points: size, scale: 1),
                    bits: 8
                )
            )
            context.draw(image, in: CGRect(origin: .zero, size: size))
            bytes = try #require(context.data)
                .assumingMemoryBound(to: UInt8.self)
        }

        /// The pixel's colour, eight bits a channel.
        func color(_ x: Int, _ y: Int) -> UInt32 {
            let at = y * context.bytesPerRow + x * 4
            return UInt32(bytes[at]) << 16 | UInt32(bytes[at + 1]) << 8
                | UInt32(bytes[at + 2])
        }

        func hex(_ x: Int, _ y: Int) -> String {
            String(format: "#%06X", color(x, y))
        }
    }

    static func grey(_ level: CGFloat) -> CGColor {
        CGColor(srgbRed: level, green: level, blue: level, alpha: 1)
    }

    /// A screen of `base` with `spots`, in points from the top left.
    static func picture(
        _ base: CGColor,
        _ spots: [(CGRect, CGColor)] = []
    ) throws -> CGImage {
        let size = geometry.screen
        let context = try #require(
            LookWallpaperDrawing.bitmap(
                ScreenCanvas(points: size, scale: 1),
                bits: 8
            )
        )
        context.setFillColor(base)
        context.fill(CGRect(origin: .zero, size: size))
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        for (rect, color) in spots {
            context.setFillColor(color)
            context.fillEllipse(in: rect)
        }
        return try #require(context.makeImage())
    }

    /// A spot over the small lines, `share` of their width.
    static func spot(_ share: CGFloat) -> CGRect {
        let lines = seat.line.union(seat.hint)
        return CGRect(
            x: lines.midX - lines.width * share / 2,
            y: lines.midY - 30,
            width: lines.width * share,
            height: 60
        )
    }

    /// Two hundred discs of every hue and lightness.
    static func busy() throws -> CGImage {
        var dice = LookPatternDice(3)
        let spots = (0..<200).map { _ in
            let side = dice.roll(60...220)
            return (
                CGRect(
                    x: dice.roll(-100...1440),
                    y: dice.roll(-100...900),
                    width: side,
                    height: side
                ),
                CGColor(
                    srgbRed: dice.roll(0...1),
                    green: dice.roll(0...1),
                    blue: dice.roll(0...1),
                    alpha: 1
                )
            )
        }
        return try picture(grey(0.5), spots)
    }

    /// The contrast that 98 of 100 drawn pixels reach behind the name
    /// and behind the small lines: the rest are specks and hairlines.
    private static func contrasts(
        _ image: CGImage,
        onLight: Bool,
        in seat: LookCaptionSeat
    ) throws -> (name: Double, lines: Double) {
        let pixels = try Pixels(image)
        let ink = NSColor(
            onLight ? SettingsTheme.lookGround : SettingsTheme.plateInk
        )
        let rgb = try #require(ink.usingColorSpace(.sRGB))
        let text =
            "#"
            + [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
            .map(HexColor.byte).joined()
        // One reading per colour: a picture repeats its few.
        var ratios: [UInt32: Double] = [:]
        func ratio(_ color: UInt32) throws -> Double {
            if let known = ratios[color] { return known }
            let read = try #require(
                ColorVision.contrast(text, String(format: "#%06X", color))
            )
            ratios[color] = read
            return read
        }
        func lowest(_ rect: CGRect) throws -> Double {
            var all: [Double] = []
            for y in Int(rect.minY) + 1..<Int(rect.maxY) {
                for x in stride(
                    from: Int(rect.minX) + y % 2,
                    to: Int(rect.maxX),
                    by: 2
                ) {
                    all.append(try ratio(pixels.color(x, y)))
                }
            }
            all.sort()
            return all[all.count / 50]
        }
        return (
            try lowest(seat.name),
            try [seat.line, seat.hint, seat.button]
                .filter { !$0.isEmpty }.map(lowest).min() ?? 0
        )
    }

    static func expectReads(
        _ image: CGImage,
        _ shade: LookCaptionShade,
        _ name: String,
        in seat: LookCaptionSeat = seat
    ) throws {
        let low = try contrasts(image, onLight: shade.onLight, in: seat)
        #expect(low.name >= 3, "\(name): \(low)")
        #expect(low.lines >= 4.5, "\(name): \(low)")
    }

    @Test("the text reads over any picture, at 4.5:1 and 3:1")
    func everyPictureReads() throws {
        let blue = CGColor(srgbRed: 0.05, green: 0.15, blue: 0.4, alpha: 1)
        let cases: [(String, CGImage, light: Bool, shaded: Bool)] = [
            ("black", try Self.picture(Self.grey(0)), false, false),
            ("white", try Self.picture(Self.grey(1)), true, false),
            (
                "dark, bright spot",
                try Self.picture(blue, [(Self.spot(0.3), Self.grey(1))]),
                false, true
            ),
            (
                "light, dark spot",
                try Self.picture(
                    Self.grey(0.95),
                    [(Self.spot(0.3), Self.grey(0))]
                ),
                true, true
            ),
        ]
        for (name, image, light, shaded) in cases {
            let drawn = LookPicture(image, behind: Self.seat)
            let shade = try #require(drawn.caption)
            #expect(shade.onLight == light, "\(name)")
            #expect((shade.strength > 0) == shaded, "\(name)")
            try Self.expectReads(drawn.image, shade, name)
        }
        for (name, image) in [
            ("busy", try Self.busy()),
            ("middle grey", try Self.picture(Self.grey(0.5))),
        ] {
            let drawn = LookPicture(image, behind: Self.seat)
            try Self.expectReads(
                drawn.image,
                try #require(drawn.caption),
                name
            )
        }
    }

    /// Live, and with the shade drawn into the smooth picture; the
    /// button's words too (#3977).
    @Test("the text reads over every shipped look")
    func shippedLooksRead() async throws {
        let settings = TilingSettings()
        for look in LookPickerGroundTests.shipped {
            let entry = LookPickerEntry(
                look: look,
                kind: .bundled,
                ownWallpaper: .replaces
            )
            let seat = LookCaptionSeat(Self.geometry, hasButton: true)
            let shade = try #require(
                LookPickerGroundDrawing.shade(
                    entry,
                    over: settings,
                    in: Self.geometry
                )()
            )
            let live = try LookRingProbe.bitmap(
                LookPickerBackdropLayer(
                    entry: entry,
                    settings: settings,
                    shade: shade,
                    geometry: Self.geometry
                )
                .frame(width: 1440, height: 900),
                scale: 1
            )
            try Self.expectReads(
                try #require(live.cgImage),
                shade,
                look.name,
                in: seat
            )
            guard #available(macOS 26, *) else { continue }
            let smooth = await LookPickerGroundDrawing.draw(
                entry,
                over: settings,
                in: Self.geometry,
                scale: 1,
                shade: shade
            )
            try Self.expectReads(
                try #require(smooth),
                shade,
                look.name,
                in: seat
            )
        }
    }

    /// No letter stands there, though the shade's box reaches it.
    @Test("bright spots beside the words darken nothing")
    func cornersAskForNothing() throws {
        let base = CGColor(srgbRed: 0.25, green: 0.38, blue: 0.5, alpha: 1)
        let text = Self.seat.text
        // Beside the hint, and above the line's ends.
        let spots = [text.minX, text.maxX - 40].flatMap { x in
            [text.minY, text.maxY - 24].map { y in
                (CGRect(x: x, y: y, width: 40, height: 24), Self.grey(1))
            }
        }
        let shade = try #require(
            LookCaptionShade.measured(
                try Self.picture(base, spots),
                in: Self.seat
            )
        )
        #expect(shade.strength == 0)
        let middle = try #require(
            LookCaptionShade.measured(
                try Self.picture(base, [(Self.spot(0.1), Self.grey(1))]),
                in: Self.seat
            )
        )
        #expect(middle.strength > 0)
        // Past saving at the shade's thin edge: left as it is.
        let thin = LookCaptionShade.fitting([
            LookCaptionCell(
                color: SIMD3(0.1, 0.1, 0.1),
                contrast: 4.5,
                count: 90
            ),
            LookCaptionCell(
                color: SIMD3(repeating: 1),
                contrast: 4.5,
                share: 0.2,
                count: 10
            ),
        ])
        #expect(thin.strength == 0)
    }

    /// Outside its ellipse the picture is the user's own, untouched.
    @Test("the shade stays behind the text")
    func staysBehindTheText() throws {
        let white = try Self.picture(
            CGColor(srgbRed: 0.1, green: 0.1, blue: 0.1, alpha: 1),
            [(Self.spot(0.3), Self.grey(1))]
        )
        let drawn = LookPicture(white, behind: Self.seat).image
        let pixels = try Pixels(drawn)
        let ellipse = Self.seat.ellipse
        for (x, y) in [
            (10, 10), (720, 300), (Int(ellipse.minX) - 4, Int(ellipse.midY)),
            (Int(ellipse.minX) + 4, Int(ellipse.minY) + 4),
        ] {
            #expect(pixels.hex(x, y) == "#1A1A1A")
        }
        #expect(LookCaptionSeat.share(at: 0) == 1)
        #expect(LookCaptionSeat.share(at: 1) == 0)
    }

    /// A grey patch over a blue picture is what Kiwi 11's first shade
    /// drew.
    @Test("a shaded colour keeps its hue and a grey stays grey")
    func keepsTheHue() {
        let bright = SIMD3<Float>(0.35, 0.65, 1)
        func cells(_ color: SIMD3<Float>) -> [LookCaptionCell] {
            [LookCaptionCell(color: color, contrast: 4.5)]
        }
        // Held to light ink by a wide dark area.
        let mixed =
            cells(bright)
            + Array(repeating: cells(SIMD3(0, 0.02, 0.1))[0], count: 20)
        let shade = LookCaptionShade.fitting(mixed)
        #expect(!shade.onLight && shade.strength > 0)
        #expect(shade.tone.z > shade.tone.x * 1.5, "\(shade.tone)")
        let under = shade.over(bright)
        #expect(under.z > under.y && under.y > under.x)
        let vivid = { (c: SIMD3<Float>) in 1 - c.min() / c.max() }
        #expect(vivid(under) >= vivid(bright))
        let grey = LookCaptionShade.fitting(
            cells(SIMD3(repeating: 0.5))
        ).over(SIMD3(repeating: 0.5))
        #expect(abs(grey.x - grey.z) < 0.001 && abs(grey.x - grey.y) < 0.001)
    }
}
