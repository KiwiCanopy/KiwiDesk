import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The app icon's window hidden in each shipped look's picture
/// (owner, 2026-12-18): drawn with and without its egg, a picture
/// differs where the mock put the egg and nowhere else. On the main
/// actor it draws fourteen pictures at a laptop's size and twelve
/// each at a wide desktop screen's and a portrait screen's.
@Suite("Look eggs")
@MainActor
struct LookEggTests {
    /// The screen the mocks were drawn on, in points.
    nonisolated private static let screen = CGSize(width: 1728, height: 1117)
    /// Screens of other shapes: 16:9 where the mocks' is 16:10, and
    /// a portrait one.
    nonisolated private static let wide = CGSize(width: 2560, height: 1440)
    nonisolated private static let tall = CGSize(width: 1117, height: 1728)

    /// Where each egg stands on that screen, read off the owner's
    /// mocks, with a few points to spare. Kiwi 11's stars reach across
    /// the sky, so its box is the sky's top part.
    private static let boxes: [LookPattern: CGRect] = [
        .sakura: CGRect(x: 1377, y: 452, width: 33, height: 33),
        .kiwiOS09: CGRect(x: 1500, y: 385, width: 110, height: 105),
        .tiler: CGRect(x: 928, y: 338, width: 145, height: 212),
        .glass: CGRect(x: 1428, y: 657, width: 224, height: 167),
        .pill: CGRect(x: 920, y: 597, width: 348, height: 340),
        .kiwi11: CGRect(x: 0, y: 0, width: 1728, height: 470),
    ]

    @Test("each look's egg is drawn where its mock put it, and only there")
    func eggsStandInTheirBoxes() throws {
        for pattern in LookPattern.allCases {
            let box = try #require(Self.boxes[pattern], "\(pattern)")
            let inks = try Self.inks(pattern, Self.screen)
            let with = try Self.drawing(pattern, inks, eggs: true)
            let without = try Self.drawing(pattern, inks, eggs: false)
            let changed = Self.changed(with, without)
            #expect(changed.count > 20, "\(pattern): \(changed.count)")
            let astray = changed.filter { !box.contains($0) }
            #expect(astray.isEmpty, "\(pattern): \(astray.prefix(3))")
        }
    }

    /// The window Kiwi 11's stars trace stands at the top right, each
    /// corner and split star a bright point within 3 points of where
    /// the owner's mock put it, scaled with the picture and, on a
    /// screen too narrow for it, moved left as one.
    @Test(
        "Kiwi 11's stars trace the window at the top right",
        arguments: [screen, wide, tall]
    )
    func starsTraceTheWindow(on size: CGSize) throws {
        let inks = try Self.inks(.kiwi11, size)
        let with = try Self.drawing(.kiwi11, inks, eggs: true, on: size)
        let without = try Self.drawing(.kiwi11, inks, eggs: false, on: size)
        let unit = RisingKiwi.radius(in: size) / RisingKiwi.radius
        let grow = unit / Self.screen.height
        let shift = RisingKiwi.windowShift(width: size.width, unit: unit)
        for star in Self.windowStars {
            let place = CGPoint(
                x: size.width / 2 + (star.x - Self.screen.width / 2) * grow
                    + shift,
                y: star.y * grow
            )
            let lift = Self.brightest(with, without, near: place)
            #expect(lift > 30, "\(size) \(star): \(lift)")
        }
    }

    /// The window's corners, the ends of its split and the middle of
    /// its right side, in points, from the owner's mock.
    private static let windowStars = [
        CGPoint(x: 1392.5, y: 208.1), CGPoint(x: 1525.1, y: 221.0),
        CGPoint(x: 1508.3, y: 315.4), CGPoint(x: 1370.9, y: 303.0),
        CGPoint(x: 1454.8, y: 212.1), CGPoint(x: 1451.5, y: 313.7),
        CGPoint(x: 1446.6, y: 255.2), CGPoint(x: 1525.3, y: 255.6),
    ]

    /// On a screen of another shape every egg is still drawn, wholly
    /// on the screen, and its changes stay within its mock box grown
    /// by the shape's `u`.
    @Test(
        "each look's egg is drawn on screens of other shapes too",
        arguments: [wide, tall]
    )
    func eggsHoldOnOtherShapes(on size: CGSize) throws {
        for pattern in LookPattern.allCases {
            try Self.expectWhole(pattern, on: size)
        }
    }

    /// KiwiOS 09's cut seed and Pill's capsules stay whole on an
    /// ultrawide screen too.
    @Test("KiwiOS 09's and Pill's eggs are drawn on an ultrawide screen")
    func eggsHoldOnUltrawide() throws {
        for pattern in [LookPattern.kiwiOS09, .pill] {
            try Self.expectWhole(
                pattern,
                on: CGSize(width: 3440, height: 1440)
            )
        }
    }

    /// KiwiOS 09's seed is cut in the colour of the band it stands
    /// on: the pixel the cut changes most takes the ground just
    /// beside the seed (owner, 2026-12-19).
    @Test("KiwiOS 09's cut takes the band's colour")
    func kiwiOSCutTakesTheBand() throws {
        let inks = try Self.inks(.kiwiOS09, Self.screen)
        let with = try Self.drawing(.kiwiOS09, inks, eggs: true)
        let without = try Self.drawing(.kiwiOS09, inks, eggs: false)
        let most = try #require(
            Self.changed(with, without).max {
                Self.apart(with, without, $0) < Self.apart(with, without, $1)
            }
        )
        let cut = Self.colour(with, at: most)
        let band = Self.colour(with, at: CGPoint(x: 1530, y: 400))
        #expect(
            abs(cut.red - band.red) <= 3 && abs(cut.blue - band.blue) <= 3,
            "cut \(cut) beside \(band)"
        )
    }

    /// The egg of `pattern` is drawn on a screen of `size`, wholly on
    /// it, and within its mock box grown by the shape's `u`.
    private static func expectWhole(
        _ pattern: LookPattern,
        on size: CGSize
    ) throws {
        let grow = unit(size) / unit(screen)
        let box = try #require(boxes[pattern], "\(pattern)")
        let inks = try inks(pattern, size)
        let changed = changed(
            try drawing(pattern, inks, eggs: true, on: size),
            try drawing(pattern, inks, eggs: false, on: size)
        )
        #expect(changed.count > 20, "\(pattern): \(changed.count)")
        let xs = changed.map(\CGPoint.x)
        let ys = changed.map(\CGPoint.y)
        let (left, right) = (xs.min() ?? 0, xs.max() ?? 0)
        let (top, bottom) = (ys.min() ?? 0, ys.max() ?? 0)
        #expect(
            right - left <= box.width * grow
                && bottom - top <= box.height * grow,
            "\(pattern): \(right - left) x \(bottom - top)"
        )
        #expect(
            left > 0 && top > 0 && right < size.width - 1
                && bottom < size.height - 1,
            "\(pattern) cut at \(size): \(left)...\(right)"
        )
    }

    /// Tiler splits a quiet tile on every shape: never the one rimmed
    /// in the second accent, whose rim is warmer than it is blue.
    @Test(
        "Tiler's egg never splits an accent tile",
        arguments: [screen, wide, tall]
    )
    func tilerSplitsAQuietTile(on size: CGSize) throws {
        let inks = try Self.inks(.tiler, size)
        let with = try Self.drawing(.tiler, inks, eggs: true, on: size)
        let without = try Self.drawing(.tiler, inks, eggs: false, on: size)
        let changed = Self.changed(with, without)
        let right = try #require(changed.map(\CGPoint.x).max())
        let ys = changed.map(\CGPoint.y)
        let middle = ((ys.min() ?? 0) + (ys.max() ?? 0)) / 2
        // The rim beside the split's right end, a point past it.
        let rim = Self.colour(with, at: CGPoint(x: right + 1, y: middle))
        #expect(rim.blue >= rim.red, "\(size): \(rim)")
    }

    /// The chooser passes over a tile that is not quiet, however well
    /// it sits, and over one shaped past 1:3.
    @Test("Tiler's chooser skips loud and sliver tiles")
    func tilerChooserSkips() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let spot = CGPoint(x: 580, y: 320)
        let fit = CGRect(x: 520, y: 230, width: 120, height: 178)
        let away = CGRect(x: 100, y: 100, width: 120, height: 178)
        let sliver = CGRect(x: 560, y: 100, width: 40, height: 600)
        let pick = { (tiles: [(rect: CGRect, quiet: Bool)]) in
            LookPatternPen.eggTile(tiles, near: spot, on: screen, u: 8)
        }
        #expect(pick([(fit, true), (away, true)]) == 0)
        #expect(pick([(fit, false), (away, true)]) == 1)
        #expect(pick([(sliver, true), (away, true)]) == 1)
    }

    private static func unit(_ size: CGSize) -> CGFloat {
        min(size.height, size.width * 0.9) / 100
    }

    /// The most a pixel within 3 points of `point` brightens, in levels
    /// of its brightest channel.
    private static func brightest(
        _ a: NSBitmapImageRep,
        _ b: NSBitmapImageRep,
        near point: CGPoint
    ) -> Int {
        guard let x = a.bitmapData, let y = b.bitmapData,
            a.bytesPerRow == b.bytesPerRow
        else { return 0 }
        let step = a.bitsPerPixel / 8
        var most = 0
        for row in Int(point.y) - 3...Int(point.y) + 3 {
            for column in Int(point.x) - 3...Int(point.x) + 3 {
                let at = row * a.bytesPerRow + column * step
                for channel in 0..<3 {
                    most = max(
                        most,
                        Int(x[at + channel]) - Int(y[at + channel])
                    )
                }
            }
        }
        return most
    }

    /// How far the pixel at `point` differs, in levels of its most
    /// changed channel.
    private static func apart(
        _ a: NSBitmapImageRep,
        _ b: NSBitmapImageRep,
        _ point: CGPoint
    ) -> Int {
        guard let x = a.bitmapData, let y = b.bitmapData else { return 0 }
        let at =
            Int(point.y) * a.bytesPerRow + Int(point.x) * a.bitsPerPixel / 8
        return (0..<3).map { abs(Int(x[at + $0]) - Int(y[at + $0])) }.max()
            ?? 0
    }

    private static func colour(
        _ image: NSBitmapImageRep,
        at point: CGPoint
    ) -> (red: Int, blue: Int) {
        guard let data = image.bitmapData else { return (0, 0) }
        let at =
            Int(point.y) * image.bytesPerRow
            + Int(point.x) * image.bitsPerPixel / 8
        return (Int(data[at]), Int(data[at + 2]))
    }

    private static func inks(
        _ pattern: LookPattern,
        _ size: CGSize
    ) throws -> LookGroundInks {
        let look = try #require(
            LookCatalog.bundled(sizes: [size])
                .first { $0.name == pattern.rawValue }
        )
        return LookGroundInks(look.painted(over: TilingSettings()))
    }

    private static func drawing(
        _ pattern: LookPattern,
        _ inks: LookGroundInks,
        eggs: Bool,
        on size: CGSize = screen
    ) throws -> NSBitmapImageRep {
        try LookRingProbe.bitmap(
            Canvas { context, size in
                pattern.draw(
                    with: LookPatternPen(
                        context: context,
                        size: size,
                        inks: inks,
                        stage: .wallpaper,
                        eggs: eggs
                    )
                )
            }
            .frame(width: size.width, height: size.height),
            scale: 1
        )
    }

    /// The points whose colour differs by more than 4 levels.
    private static func changed(
        _ a: NSBitmapImageRep,
        _ b: NSBitmapImageRep
    ) -> [CGPoint] {
        guard let x = a.bitmapData, let y = b.bitmapData,
            a.bytesPerRow == b.bytesPerRow, a.pixelsHigh == b.pixelsHigh
        else { return [CGPoint(x: -1, y: -1)] }
        let step = a.bitsPerPixel / 8
        var out: [CGPoint] = []
        for row in 0..<a.pixelsHigh {
            for column in 0..<a.pixelsWide {
                let at = row * a.bytesPerRow + column * step
                let apart = (0..<3).contains {
                    abs(Int(x[at + $0]) - Int(y[at + $0])) > 4
                }
                if apart {
                    out.append(CGPoint(x: column, y: row))
                }
            }
        }
        return out
    }
}
