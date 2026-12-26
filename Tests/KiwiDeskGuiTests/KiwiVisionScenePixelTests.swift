import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The small KiwiVision desk shows its dim and its blur at the size a
/// card's head draws it (#4152 ▸ lane 8c), read off the pixels at a
/// fixed 2x: a page capture drops SwiftUI's blur.
@Suite("KiwiVision picture's haze (#4152)")
@MainActor
struct KiwiVisionScenePixelTests {
    /// The hazed top-right window: its mean light, and how much the
    /// light changes from one pixel to the next.
    private struct Haze {
        var light = 0.0
        var detail = 0.0
    }

    private func haze(
        dim: Double,
        blurs: Bool,
        dark: Bool
    ) throws -> Haze {
        let scene = KiwiVisionScene(
            dimPercent: dim,
            blurs: blurs,
            darkWindows: dark,
            settings: TilingSettings()
        )
        let renderer = ImageRenderer(
            content: scene.environment(\.colorScheme, dark ? .dark : .light)
        )
        renderer.scale = 2
        let rep = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
        let columns = rep.pixelsWide * 58 / 100..<rep.pixelsWide * 92 / 100
        let rows = rep.pixelsHigh * 14 / 100..<rep.pixelsHigh * 44 / 100
        var result = Haze()
        for x in columns {
            var above: Double?
            for y in rows {
                let color = try #require(
                    rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB)
                )
                let light =
                    0.2126 * color.redComponent
                    + 0.7152 * color.greenComponent
                    + 0.0722 * color.blueComponent
                result.light += light
                result.detail += abs(light - (above ?? light))
                above = light
            }
        }
        let count = Double(columns.count * rows.count)
        result.light /= count
        result.detail /= count
        return result
    }

    @Test("blur smears the hazed window's lines", arguments: [false, true])
    func blurShows(dark: Bool) throws {
        let sharp = try haze(dim: 0, blurs: false, dark: dark)
        let soft = try haze(dim: 0, blurs: true, dark: dark)
        #expect(sharp.detail > 0.005, "nothing drawn: \(sharp)")
        #expect(soft.detail < sharp.detail * 0.5, "\(soft), \(sharp)")
    }

    @Test("dim darkens the hazed window", arguments: [false, true])
    func dimShows(dark: Bool) throws {
        let clear = try haze(dim: 0, blurs: false, dark: dark)
        let dimmed = try haze(dim: 60, blurs: false, dark: dark)
        #expect(clear.light > 0.05, "nothing drawn: \(clear)")
        #expect(dimmed.light < clear.light * 0.7, "\(dimmed), \(clear)")
    }
}
