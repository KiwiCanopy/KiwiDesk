import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The app icon's window hidden in each shipped look's picture
/// (owner, 2026-12-18): drawn with and without its egg, a picture
/// differs where the mock put the egg and nowhere else. On the main
/// actor it draws fourteen pictures at a laptop's size and twelve at
/// a wide desktop screen's.
@Suite("Look eggs")
@MainActor
struct LookEggTests {
    /// The screen the mocks were drawn on, in points.
    private static let screen = CGSize(width: 1728, height: 1117)
    /// A screen of another shape, 16:9 where the mocks' is 16:10.
    private static let wide = CGSize(width: 2560, height: 1440)

    /// Where each egg stands on that screen, read off the owner's
    /// mocks, with a few points to spare. Kiwi 11's stars reach across
    /// the sky, so its box is the sky's top part.
    private static let boxes: [LookPattern: CGRect] = [
        .sakura: CGRect(x: 1377, y: 452, width: 33, height: 33),
        .kiwiOS09: CGRect(x: 1219, y: 260, width: 91, height: 91),
        .tiler: CGRect(x: 928, y: 338, width: 145, height: 212),
        .glass: CGRect(x: 780, y: 380, width: 320, height: 240),
        .pill: CGRect(x: 24, y: 82, width: 414, height: 325),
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
    /// the owner's mock put it.
    @Test("Kiwi 11's stars trace the window at the top right")
    func starsTraceTheWindow() throws {
        let inks = try Self.inks(.kiwi11, Self.screen)
        let with = try Self.drawing(.kiwi11, inks, eggs: true)
        let without = try Self.drawing(.kiwi11, inks, eggs: false)
        for star in Self.windowStars {
            let lift = Self.brightest(with, without, near: star)
            #expect(lift > 30, "\(star): \(lift)")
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

    /// On a screen of another shape every egg is still drawn, and its
    /// changes stay within its mock box grown by the shape's `u`.
    @Test("each look's egg is drawn on a 16:9 screen too")
    func eggsHoldOnAWideScreen() throws {
        let grow = Self.unit(Self.wide) / Self.unit(Self.screen)
        for pattern in LookPattern.allCases {
            let box = try #require(Self.boxes[pattern], "\(pattern)")
            let inks = try Self.inks(pattern, Self.wide)
            let changed = Self.changed(
                try Self.drawing(pattern, inks, eggs: true, on: Self.wide),
                try Self.drawing(pattern, inks, eggs: false, on: Self.wide)
            )
            #expect(changed.count > 20, "\(pattern): \(changed.count)")
            let xs = changed.map(\CGPoint.x)
            let ys = changed.map(\CGPoint.y)
            let width = (xs.max() ?? 0) - (xs.min() ?? 0)
            let height = (ys.max() ?? 0) - (ys.min() ?? 0)
            #expect(
                width <= box.width * grow && height <= box.height * grow,
                "\(pattern): \(width) x \(height)"
            )
        }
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
