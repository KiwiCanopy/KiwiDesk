import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The gaps drawing at the head of the Gaps card wears the draft's
/// focus ring on its first window alone (#4152 ▸ lane 8c), read off
/// the drawn pixels at a fixed 2x.
@Suite("Gaps picture (#4152)")
@MainActor
struct GapsPictureTests {
    /// Pure magenta pixels per quarter of the drawing's screen:
    /// top-left, top-right, bottom-left, bottom-right.
    private func ringPixels(
        _ change: (inout BorderStyle) -> Void
    ) throws -> [Int] {
        try magenta(outer: 40, margin: 0, change)
    }

    /// The magenta pixels by quarter, `margin` points of ground
    /// around the drawing; a fifth count is what falls in the margin.
    private func magenta(
        outer: CGFloat,
        margin: CGFloat,
        _ change: (inout BorderStyle) -> Void
    ) throws -> [Int] {
        LocalizationManager.shared.select("en")
        var border = BorderStyle()
        border.enabled = true
        border.focusedColor = "#FF00FF"
        border.sheen = 0
        border.width = 10
        change(&border)
        let gaps = Gaps(
            outer: Gaps.Outer(
                top: outer,
                bottom: outer,
                left: outer,
                right: outer
            ),
            inner: Gaps.Inner(horizontal: 40, vertical: 40)
        )
        let renderer = ImageRenderer(
            content: GapsDiagram(
                outer: gaps.outer,
                inner: gaps.inner,
                border: border
            )
            .frame(width: 420)
            .padding(margin)
            .environmentObject(LocalizationManager.shared)
        )
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let rep = NSBitmapImageRep(cgImage: image)
        #expect(rep.pixelsHigh >= 190, "the drawing is not 96 pt tall")
        var quarters = [0, 0, 0, 0]
        var spilled = 0
        let edge = Int(margin * 2)
        for y in 0..<rep.pixelsHigh {
            for x in 0..<(280 + edge * 2) {
                guard
                    let c = rep.colorAt(x: x, y: y)?
                        .usingColorSpace(.sRGB),
                    c.alphaComponent > 0.9, c.redComponent > 0.8,
                    c.blueComponent > 0.8, c.greenComponent < 0.35
                else { continue }
                guard x >= edge, y >= edge else {
                    spilled += 1
                    continue
                }
                quarters[
                    (y < rep.pixelsHigh / 2 ? 0 : 2) + (x - edge < 140 ? 0 : 1)
                ] += 1
            }
        }
        return margin > 0 ? quarters + [spilled] : quarters
    }

    @Test("only the first window wears the ring")
    func firstWindowAlone() throws {
        let drawn = try ringPixels { _ in }
        #expect(drawn[0] > 200, "\(drawn)")
        #expect(drawn[1...].allSatisfy { $0 == 0 }, "\(drawn)")
    }

    @Test("the ring follows the switch and the width")
    func followsTheDraft() throws {
        #expect(try ringPixels { $0.enabled = false }.allSatisfy { $0 == 0 })
        let thin = try ringPixels { $0.width = 1 }[0]
        let wide = try ringPixels { $0.width = 20 }[0]
        #expect(thin > 0 && wide > thin * 2, "\(thin), \(wide)")
    }

    /// The screen's edge cuts a wide ring over a narrow gap.
    @Test("the ring never leaves the drawn screen")
    func staysOnTheScreen() throws {
        let drawn = try magenta(outer: 0, margin: 8) { $0.width = 20 }
        #expect(drawn[0] > 200 && drawn[4] == 0, "\(drawn)")
    }

    /// A square ring keeps its corners, a rounded one cuts them.
    @Test("the ring follows the corners")
    func followsTheCorners() throws {
        let round = try ringPixels { $0.cornerStyle = .rounded }[0]
        let square = try ringPixels { $0.cornerStyle = .square }[0]
        #expect(square > round, "\(square), \(round)")
    }

    /// The card hands the drawing the draft's gaps in force, first.
    @Test("the drawing heads the Gaps card")
    func headsTheCard() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/GapsAndBorders/"
                        + "GapsEditor.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            source.contains(
                "SettingsSection(SettingsCatalog.gapsAndBorders.gapsCard,"
                    + "help:GapsBordersGateHelp.followingGaps){"
                    + "GapsDiagram(outer:gaps.outer,inner:gaps.inner,"
                    + "border:style)"
            )
        )
    }
}
