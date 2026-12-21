import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// "Wear with Wallpaper"'s face (#4180 ▸ Ruling): rest, hover and
/// press read as three steps of the caption's ink. Spend: three
/// small renders at 2x.
@Suite("Look picker's wallpaper button face (#4180)", .tags(.census))
@MainActor
struct LookWallpaperButtonStyleTests {
    @Test("the fill climbs rest, hover, press, and a press needs the pointer")
    func fillLadder() {
        let fill = LookWallpaperButtonStyle.fill
        #expect(fill(false, false) == 0)
        #expect(fill(false, true) == 0.22)
        #expect(fill(true, true) == 0.32)
        #expect(fill(true, false) == 0)
    }

    /// Black ink on white, so a darker inside means more fill.
    private func inside(_ fill: Double) throws -> CGFloat {
        let renderer = ImageRenderer(
            content: Text(verbatim: "Wear")
                .padding(.horizontal, 14)
                .frame(height: 26)
                .modifier(LookWallpaperButtonStyle.Face(fill: fill))
                .foregroundStyle(.black)
                .padding(4)
                .background(.white)
        )
        renderer.scale = 2
        renderer.isOpaque = true
        let image = try #require(renderer.cgImage)
        let rep = NSBitmapImageRep(cgImage: image)
        // Inside the capsule, left of the label: (4 + 7, 4 + 13) pt.
        let color = try #require(
            rep.colorAt(x: 22, y: 34)?.usingColorSpace(.deviceGray)
        )
        return color.whiteComponent
    }

    @Test("rest, hover and press draw three distinct shades")
    func facesDiffer() throws {
        let rest = try inside(0)
        let hover = try inside(LookWallpaperButtonStyle.hoverFill)
        let pressed = try inside(LookWallpaperButtonStyle.pressedFill)
        #expect(rest > 0.95)
        #expect(hover < rest - 0.15)
        #expect(pressed < hover - 0.05)
    }

    private func squeezed(_ name: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/LookPicker/" + name)
        ).split(whereSeparator: \.isWhitespace).joined()
    }

    /// The gate is read on every draw: a stored phase would keep a
    /// hover through a drawing the pointer started.
    @Test("the button wears this face, gated by the phase it draws in")
    func buttonUsesTheStyle() throws {
        let source = try squeezed("LookPickerWallpaperButton.swift")
        #expect(
            source.contains(
                ".buttonStyle(LookWallpaperButtonStyle(hovered:"
                    + "pointerOver&&model.phase==.browsing))"
            )
        )
        #expect(source.contains(".onHover{pointerOver=$0}"))
        #expect(!source.contains(".buttonStyle(.plain)"))
    }

    @Test("the style stays on the look picker's wallpaper button")
    func styleStaysInThePicker() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var uses: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: root)
        where file.lastPathComponent != "LookWallpaperButtonStyle.swift" {
            let count = try SourceScan.blankedSource(at: file)
                .matches(of: /\bLookWallpaperButtonStyle\b/).count
            if count > 0 { uses[file.lastPathComponent] = count }
        }
        #expect(uses == ["LookPickerWallpaperButton.swift": 1])
    }

    @Test("the face reads the press")
    func styleFeedsItsInputs() throws {
        let source = try squeezed("LookWallpaperButtonStyle.swift")
        #expect(source.contains("pressed:configuration.isPressed,"))
    }
}
