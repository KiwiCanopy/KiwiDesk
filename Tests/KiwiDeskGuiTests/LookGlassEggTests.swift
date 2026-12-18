import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Glass's egg, the app icon's panes set into one sheet (owner,
/// 2026-12-18): on every screen shape it stands wholly on the screen
/// and inside the one sheet it is set into. On the main actor it
/// draws eight pictures.
@Suite("Look eggs: Glass")
@MainActor
struct LookGlassEggTests {
    @Test(
        "Glass's panes stand inside one sheet, wholly on the screen",
        arguments: [
            CGSize(width: 1728, height: 1117),
            CGSize(width: 2560, height: 1440),
            CGSize(width: 1117, height: 1728),
            CGSize(width: 3440, height: 1440),
        ]
    )
    func panesStandInTheirSheet(on size: CGSize) throws {
        let look = try #require(
            LookCatalog.bundled(sizes: [size])
                .first { $0.name == LookPattern.glass.rawValue }
        )
        let inks = LookGroundInks(look.painted(over: TilingSettings()))
        let changed = Self.changed(
            try Self.drawing(inks, eggs: true, on: size),
            try Self.drawing(inks, eggs: false, on: size)
        )
        #expect(changed.count > 200, "\(size): \(changed.count)")
        let xs = changed.map(\CGPoint.x)
        let ys = changed.map(\CGPoint.y)
        let (left, right) = (xs.min() ?? 0, xs.max() ?? 0)
        let (top, bottom) = (ys.min() ?? 0, ys.max() ?? 0)
        #expect(
            left > 0 && top > 0 && right < size.width - 1
                && bottom < size.height - 1,
            "\(size): cut at \(left)...\(right)"
        )
        // The drawn panes are the whole frame the pen placed, so the
        // sheet check below reads their full extent.
        let centre = try #require(LookPatternPen.paneCentre(size))
        let unit = LookPatternPen.unit(size)
        let half = CGSize(
            width: LookPatternPen.paneSize.width * unit / 2,
            height: LookPatternPen.paneSize.height * unit / 2
        )
        #expect(
            abs(left - (centre.x - half.width)) <= 2
                && abs(right - (centre.x + half.width)) <= 2
                && abs(top - (centre.y - half.height)) <= 2
                && abs(bottom - (centre.y + half.height)) <= 2,
            "\(size): \(left)...\(right) x \(top)...\(bottom)"
        )
        // The sheet under the panes' middle, narrowed to where both its
        // edges stand at the panes' top and bottom rows.
        let middle = CGPoint(x: (left + right) / 2, y: (top + bottom) / 2)
        let shift = LookPatternPen.edgeOffset(at: middle.y, in: size)
        let fold = try #require(
            LookPatternPen.glassFolds(size).first {
                $0.from + shift <= middle.x && middle.x < $0.to + shift
            }
        )
        let offsets = [top, bottom].map {
            LookPatternPen.edgeOffset(at: $0, in: size)
        }
        let from = fold.from + (offsets.max() ?? 0)
        let to = fold.to + (offsets.min() ?? 0)
        #expect(
            from < left && right < to,
            "\(size): \(left)...\(right) in \(from)...\(to)"
        )
    }

    private static func drawing(
        _ inks: LookGroundInks,
        eggs: Bool,
        on size: CGSize
    ) throws -> NSBitmapImageRep {
        try LookRingProbe.bitmap(
            Canvas { context, size in
                LookPattern.glass.draw(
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

    /// The points whose colour differs by more than 2 levels.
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
                    abs(Int(x[at + $0]) - Int(y[at + $0])) > 2
                }
                if apart { out.append(CGPoint(x: column, y: row)) }
            }
        }
        return out
    }
}
