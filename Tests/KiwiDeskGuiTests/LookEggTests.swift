import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The app icon's window hidden in each shipped look's picture
/// (owner, 2026-12-18): drawn with and without its egg, a picture
/// differs where the mock put the egg and nowhere else. On the main
/// actor it draws twelve pictures at a laptop's size.
@Suite("Look eggs")
@MainActor
struct LookEggTests {
    /// The screen the mocks were drawn on, in points.
    private static let screen = CGSize(width: 1728, height: 1117)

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
            let inks = try Self.inks(pattern)
            let with = try Self.drawing(pattern, inks, eggs: true)
            let without = try Self.drawing(pattern, inks, eggs: false)
            let changed = Self.changed(with, without)
            #expect(changed.count > 20, "\(pattern): \(changed.count)")
            let astray = changed.filter { !box.contains($0) }
            #expect(astray.isEmpty, "\(pattern): \(astray.prefix(3))")
        }
    }

    /// The window Kiwi 11's stars trace stands at the top right.
    @Test("Kiwi 11's stars trace the window at the top right")
    func starsTraceTheWindow() throws {
        let inks = try Self.inks(.kiwi11)
        let changed = Self.changed(
            try Self.drawing(.kiwi11, inks, eggs: true),
            try Self.drawing(.kiwi11, inks, eggs: false)
        )
        let window = CGRect(x: 1370, y: 200, width: 160, height: 120)
        #expect(changed.filter(window.contains).count > 40)
    }

    private static func inks(_ pattern: LookPattern) throws -> LookGroundInks {
        let look = try #require(
            LookCatalog.bundled(sizes: [screen])
                .first { $0.name == pattern.rawValue }
        )
        return LookGroundInks(look.painted(over: TilingSettings()))
    }

    private static func drawing(
        _ pattern: LookPattern,
        _ inks: LookGroundInks,
        eggs: Bool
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
            .frame(width: screen.width, height: screen.height),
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
