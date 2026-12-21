import Foundation
import Testing

/// The Settings Save and the Lua adoption re-encode `gui.json`,
/// which drops the retired pocket group, past the load's crossing:
/// each runs the static crossing before its write (#2978, #3792),
/// the adoption's load having crossed nothing. A hand list, not
/// derived from `SyncWriterCensusTests`: a new `gui.json` writer
/// reachable while not GUI-managed joins it (profiles-migrations.md).
@Suite("Pocket crossing precedes each gui.json write (#3792)")
struct PocketCrossingOrderTests {
    private static let sites = [
        ("saveGuiConfig", "KiwiCore+GuiConfig.swift"),
        ("adoptConfigIntoGui", "KiwiCore+GuiAdopt.swift"),
    ]

    @Test("each writer crosses before it writes")
    func crossesBeforeWrite() throws {
        for (function, file) in Self.sites {
            let body = try SourceScan.functionBody(
                of: function,
                in: file,
                under: "App"
            )
            let cross = try #require(
                body.range(of: "Self.crossPocketVisibility("),
                "\(function)"
            )
            let write = try #require(
                body.range(
                    of: #"guiConfigStore\.save(IncludingBindings)?\("#,
                    options: .regularExpression
                ),
                "\(function)"
            )
            #expect(cross.lowerBound < write.lowerBound, "\(function)")
        }
    }
}
