import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The shapes of two eggs (owner, 2026-12-19): Pill's three capsules
/// stand clear of every capsule of the pattern, and KiwiOS 09's cut
/// parts its seed into three panes. On the main actor it draws two
/// KiwiOS 09 pictures at a laptop's size.
@Suite("Look egg shapes")
@MainActor
struct LookEggShapeTests {
    nonisolated private static let sizes = [
        CGSize(width: 1728, height: 1117), CGSize(width: 2560, height: 1440),
        CGSize(width: 1117, height: 1728), CGSize(width: 3440, height: 1440),
    ]

    /// No egg capsule or its shadow, rims included, meets a capsule
    /// or a shadow of the pattern.
    @Test("Pill's egg touches no capsule", arguments: sizes)
    func pillEggStandsClear(on size: CGSize) {
        let u = LookPatternPen.unit(size)
        let centre = LookPatternPen.eggCentre(size)
        let eggs = LookPatternPen.eggRects(size).flatMap {
            Self.withShadow($0, at: centre, u: u)
        }
        let capsules = LookPatternPen.pillCapsules(size).flatMap {
            Self.withShadow($0.rect, at: $0.centre, u: u)
        }
        #expect(!eggs.isEmpty && !capsules.isEmpty)
        for (index, egg) in eggs.enumerated() {
            let hit = capsules.firstIndex {
                !egg.intersection($0).boundingRect.isEmpty
            }
            #expect(
                hit == nil,
                "\(size): egg part \(index) meets \(hit ?? -1)"
            )
        }
    }

    /// With the egg, the seed's ink falls apart into three pieces; the
    /// cut leaves no thread of ink joining two of them.
    @Test("KiwiOS 09's cut parts the seed into three panes")
    func kiwiOSSeedFallsApart() throws {
        let box = CGRect(x: 1500, y: 385, width: 110, height: 105)
        let with = try Self.drawing(eggs: true)
        let without = try Self.drawing(eggs: false)
        #expect(Self.pieces(in: without, box) == 1)
        #expect(Self.pieces(in: with, box) == 3)
    }

    /// `KiwiSeed.middle` is the seed outline's centroid, measured on a
    /// grid over the path.
    @Test("a seed's middle is its centroid")
    func seedMiddleIsItsCentroid() {
        let path = KiwiSeed.path(100, 56)
        var (sum, count) = (0.0, 0.0)
        for x in stride(from: -101.0, through: 101.0, by: 0.25) {
            for y in stride(from: -60.0, through: 60.0, by: 0.25)
            where path.contains(CGPoint(x: x, y: y)) {
                sum += x
                count += 1
            }
        }
        #expect(abs(sum / count / 100 - KiwiSeed.middle) < 0.002)
    }

    private static func withShadow(
        _ rect: CGRect,
        at centre: CGPoint,
        u: CGFloat
    ) -> [Path] {
        let turn = CGAffineTransform(translationX: centre.x, y: centre.y)
            .rotated(by: LookPatternPen.pillSlant.radians)
        let fill = Path(roundedRect: rect, cornerRadius: rect.height / 2)
        // The rim reaches half its width past the fill.
        let rim = StrokeStyle(lineWidth: LookPatternPen.line(u: u))
        let shape = fill.union(fill.strokedPath(rim))
        let shadow = LookPatternPen.pillShadow
        return [
            shape.applying(turn),
            shape.offsetBy(dx: shadow.dx * u, dy: shadow.dy * u)
                .applying(turn),
        ]
    }

    /// How many 4-connected pieces of seed ink (red below 205) of ten
    /// pixels or more lie within `box`, the picture drawn at 2x; a
    /// lone edge pixel at the seed's tip is no pane.
    private static func pieces(
        in image: NSBitmapImageRep,
        _ box: CGRect
    ) -> Int {
        guard let data = image.bitmapData else { return 0 }
        let step = image.bitsPerPixel / 8
        let (x0, y0) = (Int(box.minX) * 2, Int(box.minY) * 2)
        let (wide, high) = (Int(box.width) * 2, Int(box.height) * 2)
        var ink = [Bool](repeating: false, count: wide * high)
        for row in 0..<high {
            for column in 0..<wide {
                let at = (y0 + row) * image.bytesPerRow + (x0 + column) * step
                ink[row * wide + column] = data[at] < 205
            }
        }
        var seen = ink.map { !$0 }
        var count = 0
        for start in ink.indices where !seen[start] {
            var stack = [start]
            var size = 0
            seen[start] = true
            while let at = stack.popLast() {
                size += 1
                let (row, column) = (at / wide, at % wide)
                for (r, c) in [
                    (row - 1, column), (row + 1, column),
                    (row, column - 1), (row, column + 1),
                ] where r >= 0 && r < high && c >= 0 && c < wide {
                    let next = r * wide + c
                    if !seen[next] {
                        seen[next] = true
                        stack.append(next)
                    }
                }
            }
            if size >= 10 { count += 1 }
        }
        return count
    }

    private static func drawing(eggs: Bool) throws -> NSBitmapImageRep {
        let size = CGSize(width: 1728, height: 1117)
        let look = try #require(
            LookCatalog.bundled(sizes: [size])
                .first { $0.name == LookPattern.kiwiOS09.rawValue }
        )
        let inks = LookGroundInks(look.painted(over: TilingSettings()))
        return try LookRingProbe.bitmap(
            Canvas { context, size in
                LookPattern.kiwiOS09.draw(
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
            scale: 2
        )
    }
}
