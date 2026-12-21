import Foundation
import Testing

/// The shelf manager wires each press site of a shelf overlay to
/// the peek on its own (#1946, #4018): the shelf panel and the
/// pocket each forward their press, so one losing its wiring
/// leaves a peek standing on that site even while the other keeps
/// its own.
@Suite("Bar peek press sites (#4018)")
struct BarPeekPressSiteTests {
    static let sites = ["overlay.onPress = {", "overlay.pocket.onPress = {"]

    @Test("each shelf press site forwards to the peek")
    func eachSiteForwards() throws {
        let manager = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/Bar/ShelfManager.swift"
                )
        )
        let made = try #require(
            SourceScan.declarationBody(after: "func makeOverlay(", in: manager)
        )
        for site in Self.sites {
            let handler = try #require(
                SourceScan.declarationBody(after: site, in: made),
                Comment(rawValue: site)
            )
            #expect(
                handler.contains("peek.pressed(on:"),
                Comment(rawValue: site)
            )
        }
    }
}
