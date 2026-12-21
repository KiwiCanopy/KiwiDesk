import Foundation
import Testing

/// Whether a bar draws is decided by the one `BarStrip.draws`
/// (#242, #4018): the managers' `sync` filter feeds `shownStrips`,
/// which floats keep clear of, and the overlays' `show` guard
/// decides what paints, so a check spelled twice lets the two
/// drift.
@Suite("Bar draw check seams (#4018)")
struct BarDrawCheckSeamTests {
    static let sites = [
        ("AppBarManager.swift", "func sync("),
        ("SpaceBarManager.swift", "func sync("),
        ("AppBarOverlay.swift", "func show("),
        ("SpaceBarOverlay.swift", "func show("),
        ("ShelfOverlay.swift", "func show("),
    ]

    @Test("every bar's sync and show take the one draw check")
    func everySiteTakesTheCheck() throws {
        let bar = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Bar")
        for (file, declaration) in Self.sites {
            let source = try SourceScan.strippedSource(
                at: bar.appendingPathComponent(file)
            )
            let body = try #require(
                SourceScan.declarationBody(after: declaration, in: source),
                Comment(rawValue: file)
            )
            #expect(
                body.contains("BarStrip.draws("),
                Comment(rawValue: file)
            )
        }
    }
}
