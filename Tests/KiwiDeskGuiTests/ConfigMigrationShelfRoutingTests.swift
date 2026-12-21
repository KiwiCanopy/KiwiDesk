import Foundation
import Testing

@testable import KiwiDeskCore

/// The shelf crossing's scoping clause (#1517). Its walk reaches
/// the bar groups by PATH — a settings root's `space_bar` and
/// `app_bar`, and the `app_bar` under `layout.monocle` /
/// `layout.scroll` — while its textual edit strips EVERY flat
/// `"space_bar"` / `"app_bar"` object in the file, by key. That
/// is safe exactly while those are the only places the keys are
/// stored: a further declarer sends the edit past the walk, and
/// the envelope's re-parse compare then falls back to
/// re-serializing the whole file — the Double drift the surgical
/// path exists to avoid (profiles-migrations.md ▸ a textual edit by KEY
/// owes the key a declarer census).
@Suite("Config migration routing — the shelf crossing", .tags(.census))
struct ConfigMigrationShelfRoutingTests {
    @Test("The bar group keys keep their declarers")
    func barGroupKeysStayScoped() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let prefix = root.path + "/"
        // Where the keys are STORED: the settings root and the
        // two bar-hosting layouts, then the files that only name
        // them — the migration steps, the palette and look apply
        // (#1684) and the API namespace tables.
        let allowed: Set<String> = [
            "Tiling/TilingSettings+Coding.swift",
            "Layouts/MonocleParams.swift",
            "Layouts/LayoutParams.swift",
            "Config/ConfigMigration+GlassDefault.swift",
            "Config/ConfigMigration+KiwiShelf.swift",
            // #1731's edge step, by path; its textual edit takes
            // the global groups alone, a layout's App Bar skipped.
            "Config/ConfigMigration+BarEdges.swift",
            // #1528's content drop: its walk scopes to `app_bar`
            // parents; its textual edit is kept only where it
            // agrees with that walk.
            "Config/ConfigMigration+AppBarContent.swift",
            // #3647's bar-map crossing: a walk by path, no
            // textual edit.
            "Config/ConfigMigration+NumberedBarMaps.swift",
            // #3644's count prefix over the same six maps, by path.
            "Config/ConfigMigration+SlotsOntoCounts.swift",
            "Appearance/ColorPalette+Apply.swift",
            "Appearance/ColorPaletteKeys.swift",
            "Appearance/ShelfLook+Apply.swift",
            "Commands/Reference/APIReference.swift",
            "Commands/Reference/APIReference+Records.swift",
        ]
        var declarers: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            guard
                source.contains("\"app_bar\"")
                    || source.contains("\"space_bar\"")
            else { continue }
            declarers.insert(
                file.path.hasPrefix(prefix)
                    ? String(file.path.dropFirst(prefix.count))
                    : file.path
            )
        }
        #expect(
            declarers == allowed,
            Comment(
                rawValue:
                    "`app_bar` / `space_bar` spelled in: "
                    + "\(declarers.sorted()) — a new stored bar "
                    + "group sends the shelf crossing's textual "
                    + "edit past its walk, or this map owes it an "
                    + "entry"
            )
        )
    }
}
