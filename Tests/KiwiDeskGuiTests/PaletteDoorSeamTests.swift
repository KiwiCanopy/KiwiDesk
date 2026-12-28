import Foundation
import Testing

/// The GUI reaches the palette library only through Core's doors
/// (#2875): no Settings file names the store's type or Core's
/// handle to it, so no alias can write past a door, and the shelf
/// reaches each write door from its own action. The store's error
/// cases, which a catch narrates, hold no store (#4387).
@Suite("Palette door seam", .tags(.census))
struct PaletteDoorSeamTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let gui = root.appendingPathComponent(
        "Sources/KiwiDesk"
    )

    /// Store spellings a GUI file may name, each holding no store.
    private static let readOnly = ["PaletteStore.StoreError"]

    @Test("no GUI file holds the palette store")
    func guiNeverHoldsTheStore() throws {
        let files = try SourceScan.censusSources(under: Self.gui)
        #expect(files.count > 100)
        for url in files {
            var source = try SourceScan.strippedSource(at: url)
            for spelling in Self.readOnly {
                source = source.replacingOccurrences(of: spelling, with: "")
            }
            for token in ["PaletteStore", "paletteLibrary"] {
                #expect(
                    !source.contains(token),
                    "\(url.lastPathComponent) names \(token)"
                )
            }
        }
    }

    @Test("the shelf's actions reach every palette write door")
    func actionsTakeTheDoors() throws {
        let url = Self.gui.appendingPathComponent(
            "Settings/Components/Looks/PaletteShelf+Actions.swift"
        )
        let flat = try SourceScan.strippedSource(at: url)
            .split(whereSeparator: \.isWhitespace).joined()
        for door in [
            "core.savePalette(", "core.renamePalette(",
            "core.deletePalette(", "core.exportPalette(",
            "core.importPalette(",
        ] {
            #expect(flat.occurrences(of: door) == 1, "\(door)")
        }
        // Save and Rename ask Core's name verdict (#2953).
        #expect(
            flat.contains("core.paletteNameVerdict(typed).isAllowed")
        )
        #expect(
            flat.contains(
                "core.paletteNameVerdict(typed,renaming:oldName)"
                    + ".isAllowed"
            )
        )
    }
}
