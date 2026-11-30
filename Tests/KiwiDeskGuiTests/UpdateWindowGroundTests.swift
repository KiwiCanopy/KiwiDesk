import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// The Update and New Screen Setup windows' ground (#3734): the
/// Settings card, opaque in both appearances, setting no
/// `foregroundStyle` — a native checkbox paints its unchecked face
/// with a hierarchical style's secondary layer (gui.md). The render
/// pins the drawn ground; the scan pins the modifier's body, since
/// a style set with the system's own layers draws no shape
/// differently and only a native control shows it.
/// `@MainActor` for `ImageRenderer` and `NSWindow`: six 20 pt
/// renders, one unshown window and one file scan.
@MainActor
@Suite("Update window ground (#3734)")
struct UpdateWindowGroundTests {
    /// The centre pixel's RGB of `view` rendered in `scheme`.
    private static func centre(
        _ view: some View,
        _ scheme: ColorScheme
    ) throws -> [Int] {
        let renderer = ImageRenderer(
            content: view.frame(width: 20, height: 20)
                .environment(\.colorScheme, scheme)
        )
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let rep = NSBitmapImageRep(cgImage: image)
        let color = try #require(
            rep.colorAt(x: image.width / 2, y: image.height / 2)?
                .usingColorSpace(.sRGB)
        )
        #expect(color.alphaComponent > 0.99, "drawn translucent")
        return [color.redComponent, color.greenComponent, color.blueComponent]
            .map { Int(($0 * 255).rounded()) }
    }

    /// Measured against the token drawn through the same renderer,
    /// so the comparison is the ground's, not the colour pipeline's.
    @Test("the ground draws the card", arguments: [ColorScheme.light, .dark])
    func drawsTheCard(scheme: ColorScheme) throws {
        let drawn = try Self.centre(
            Color.clear.updateWindowGround(),
            scheme
        )
        let card = try Self.centre(SettingsTheme.card, scheme)
        #expect(
            zip(drawn, card).allSatisfy { abs($0 - $1) <= 2 },
            "drew \(drawn), card \(card)"
        )
    }

    /// The token differs by scheme, so the check above can tell
    /// a ground that ignores the appearance.
    @Test("the card differs between the schemes")
    func schemesDiffer() throws {
        #expect(
            try Self.centre(SettingsTheme.card, .light)
                != Self.centre(SettingsTheme.card, .dark)
        )
    }

    @Test("the ground sets no foreground style")
    func setsNoStyle() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Updates/UpdateWindowView.swift"
            )
        )
        let body = try #require(
            SourceScan.declarationBody(
                after: "func updateWindowGround",
                in: source
            ),
            "updateWindowGround is gone"
        )
        #expect(body.contains("SettingsTheme.card"))
        for style in ["foregroundStyle", "foregroundColor", "glass"] {
            #expect(!body.contains(style), "the ground spells \(style)")
        }
    }

    /// The window under the ground is the card too, in both
    /// appearances, so its edges and title-bar strip match.
    @Test("the window's background is the card")
    func windowIsTheCard() throws {
        let window = UpdateWindowChrome.window(
            root: EmptyView(),
            height: UpdateWindowMetrics.minHeight
        )
        #expect(window.isOpaque)
        var drawn: [[Int]] = []
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            let appearance = try #require(NSAppearance(named: name))
            var pair: [[Int]] = []
            appearance.performAsCurrentDrawingAppearance {
                pair = [window.backgroundColor, NSColor(SettingsTheme.card)]
                    .map(Self.rgba)
            }
            #expect(pair[0] == pair[1], "\(name): \(pair)")
            drawn.append(pair[0])
        }
        #expect(drawn[0] != drawn[1], "the background froze: \(drawn)")
        #expect(drawn.allSatisfy { $0.last == 255 }, "translucent")
    }

    private static func rgba(_ color: NSColor) -> [Int] {
        guard let srgb = color.usingColorSpace(.sRGB) else { return [] }
        return [
            srgb.redComponent, srgb.greenComponent, srgb.blueComponent,
            srgb.alphaComponent,
        ]
        .map { Int(($0 * 255).rounded()) }
    }
}
