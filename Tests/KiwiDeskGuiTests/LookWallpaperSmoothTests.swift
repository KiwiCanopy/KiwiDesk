import AppKit
import Foundation
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A drawn wallpaper at full size (#3925): its gradients run without
/// stripes, its lines stay lines, and its 16-bit drawing reaches the
/// file's 8 bits by one fixed pattern. The two Glass tests draw on the
/// main actor, some 3 million pixels between them; the rest stays off.
@Suite("Look wallpaper smoothness")
struct LookWallpaperSmoothTests {
    /// Each pixel column against the two six columns away: across a
    /// smooth gradient it lies halfway, across a stripe's edge it is
    /// off by up to half the step. Drawn from a tile's 46 slices a
    /// sheet, the columns were off by 0.8 levels here; now by 0.17.
    /// The canvas gives those slices the width they had on a Mac's
    /// screen, halved.
    @Test("Glass runs from dark to lit without stripes")
    func glassHasNoStripes() async throws {
        let image = try await Self.glass(
            CGSize(width: 600, height: 540),
            scale: 2
        )
        // Where the folds run nearly upright.
        let columns = try Self.columns(of: image, rows: 536..<544, mean: 4)
        let off = (6..<columns.count - 6).map {
            abs(columns[$0] - (columns[$0 - 6] + columns[$0 + 6]) / 2)
        }.sorted()
        #expect(try #require(columns.max()) > columns[0] + 40)
        #expect(off[off.count * 9 / 10] < 0.3)
    }

    /// On a screen of one pixel a point the finest slices are thinner
    /// than a pixel. Where one ends too early the ground shows through
    /// the softened edges of its neighbours: single columns were off
    /// by 2.2 levels, and are by 0.6 now. A fold's edge is no such
    /// column, so its surroundings are left out.
    @Test("no ground shows between Glass's slices at one pixel a point")
    func glassHasNoGaps() async throws {
        let image = try await Self.glass(
            CGSize(width: 1920, height: 1080),
            scale: 1
        )
        let columns = try Self.columns(of: image, rows: 540..<548, mean: 1)
        let edges = (1..<columns.count).filter {
            abs(columns[$0] - columns[$0 - 1]) > 12
        }
        #expect(!edges.isEmpty)
        let inside = (8..<columns.count - 8).filter { x in
            !edges.contains { abs($0 - x) <= 8 }
        }
        #expect(inside.count > columns.count / 2)
        let off = inside.map {
            abs(columns[$0] - (columns[$0 - 2] + columns[$0 + 2]) / 2)
        }
        #expect(try #require(off.max()) < 1)
    }

    /// The look picker draws live, with no dither, until its smooth
    /// picture is ready (#3965), so no slice may step by a whole level
    /// of the colour that runs furthest.
    @Test("the picker's Glass steps by less than a level of colour")
    func backdropStepsStayFine() throws {
        let glass = LookCatalog.defaultLook(
            sizes: [CGSize(width: 1512, height: 982)]
        )
        var settings = TilingSettings()
        glass.admitted.apply(to: &settings)
        let inks = LookGroundInks(settings)
        let ink = LookPatternPen.glassInk(inks, 1)
        let step = { (stage: LookGround.Stage) -> Double in
            let greens = LookPatternPen.slices(for: stage).compactMap {
                NSColor(ink($0)).usingColorSpace(.sRGB)?.greenComponent
            }
            return zip(greens, greens.dropFirst())
                .map { abs($1 - $0) * 255 }.max() ?? .infinity
        }
        #expect(step(.backdrop) < 1)
        #expect(step(.wallpaper) < 0.5)
        // Where SwiftUI was seen to lose the windows in front.
        #expect(LookPatternPen.slices(for: .backdrop).count < 160)
    }

    @MainActor private static func glass(
        _ points: CGSize,
        scale: CGFloat
    ) async throws -> CGImage {
        let glass = LookCatalog.defaultLook(
            sizes: [CGSize(width: 1512, height: 982)]
        )
        var settings = TilingSettings()
        glass.admitted.apply(to: &settings)
        return try #require(
            await LookWallpaperDrawing.draw(
                glass.name,
                settings,
                ScreenCanvas(points: points, scale: scale)
            )
        )
    }

    /// The mean green level of each `count` columns of `rows`.
    private static func columns(
        of image: CGImage,
        rows: Range<Int>,
        mean count: Int
    ) throws -> [Double] {
        let data = try #require(image.dataProvider?.data as Data?)
        return (0..<image.width - count).map { x in
            var sum = 0
            for y in rows {
                for step in 0..<count {
                    sum += Int(
                        data[y * image.bytesPerRow + (x + step) * 4 + 1]
                    )
                }
            }
            return Double(sum) / Double(rows.count * count)
        }
    }

    @Test("a flat colour survives the dither, one between is averaged")
    func ditherKeepsTheMean() {
        let lifts = LookWallpaperDither.lifts
        #expect(Set(lifts).count == 64)
        for flat in 0...255 {
            let levels = lifts.map {
                LookWallpaperDither.level(UInt16(flat * 257), $0)
            }
            #expect(Set(levels) == [UInt8(flat)])
        }
        for part in [32, 64, 128, 200] {
            let sum = lifts.map {
                Int(LookWallpaperDither.level(UInt16(80 * 257 + part), $0))
            }.reduce(0, +)
            let mean = Double(sum) / 64
            #expect(abs(mean - 80 - Double(part) / 257) < 0.02)
        }
    }

    /// The rows of each strip land where they were drawn: a strip in
    /// the middle, and one that reaches past the top.
    @Test("a strip is copied to its own rows")
    func stripLands() throws {
        let canvas = ScreenCanvas(
            points: CGSize(width: 8, height: 10),
            scale: 1
        )
        let whole = try #require(LookWallpaperDrawing.bitmap(canvas, bits: 8))
        for (row, grey) in [(0, 0.2), (4, 0.4), (8, 0.8)] {
            let strip = try #require(
                LookWallpaperDrawing.bitmap(canvas, rows: 4, bits: 16)
            )
            strip.setFillColor(
                CGColor(srgbRed: grey, green: grey, blue: grey, alpha: 1)
            )
            strip.fill(CGRect(x: 0, y: 0, width: 8, height: 4))
            LookWallpaperDither.copy(strip, into: whole, at: row)
        }
        let image = try #require(whole.makeImage())
        let data = try #require(image.dataProvider?.data as Data?)
        let greys = (0..<10).map { data[$0 * image.bytesPerRow + 4] }
        let wanted: [UInt8] =
            [204, 204] + Array(repeating: 102, count: 4)
            + Array(repeating: 51, count: 4)
        #expect(greys == wanted)
    }

    /// A line scaled up with the canvas was a 15-pixel bar on a
    /// Mac's screen, in two tones where it lay over two fills.
    @Test("a pattern's lines stay fine on a full screen")
    func linesStayFine() throws {
        let line = { (height: CGFloat) -> CGFloat in
            LookPatternPen.line(u: height / 100)
        }
        #expect(line(72) == 0.6)
        #expect(line(144) > line(72))
        #expect(line(1117) < 2.5 && line(1117) > 2)
        let ground = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Looks/Ground"
            )
        for pattern in ["Glass", "Tiler", "Pill"] {
            let source = try SourceScan.strippedSource(
                at: ground.appendingPathComponent(
                    "LookPattern+\(pattern).swift"
                )
            ).filter { !$0.isWhitespace }
            #expect(source.ranges(of: "lineWidth:").count == 1)
            #expect(source.contains("lineWidth:line)"), "\(pattern)")
        }
    }
}
