import SwiftUI
import Testing

@testable import KiwiDesk

/// The brand marks a plate draws (#2859, #2871): on the light plate
/// `accentMark` is the measured `lightAccent`, on the dark one the
/// theme accent. The contrast suite
/// measures the token; this holds the palette to using it.
@Suite("Schematic palette marks")
@MainActor
struct SchematicPaletteMarkTests {
    private func palette(_ ground: PlateGround) -> SchematicPalette {
        SchematicPalette(
            accent: .pink,
            ink: .white,
            base: .black,
            ground: ground
        )
    }

    @Test("the light plate's marks are lightAccent")
    func lightMarks() {
        #expect(palette(.light).accentMark == SettingsTheme.lightAccent)
    }

    @Test("only the light plate may drop the frame")
    func frameOnLight() {
        #expect(palette(.light).frameIsOptional)
        #expect(!palette(.dark).frameIsOptional)
    }

    @Test("the dark plate's mark is the accent")
    func darkMarks() {
        #expect(palette(.dark).accentMark == SettingsTheme.accent)
    }
}
