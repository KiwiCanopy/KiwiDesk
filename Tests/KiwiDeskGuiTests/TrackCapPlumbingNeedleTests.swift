import Foundation
import Testing

/// The weight heal folds on the render's cap (#944), so the heal
/// takes the render's own input through `layoutInput` rather than
/// a context built beside it, floors each track at the setting
/// alone, never a learned floor, which plates a cell instead
/// (#3808), and the pass-scoped probe flag has ONE writer,
/// `withForcedPass`, which `KiwiCore.retile` wraps the heal in
/// so a forced render and its heal fold alike. Routing scans
/// (`SizeBoundGateNeedleTests`' polarity); the behavioral half
/// is `TrackFloorHealTests`.
@Suite("Track cap plumbing needle (#1355)", .tags(.census))
struct TrackCapPlumbingNeedleTests {
    @Test("The weight heal reads the render's own layout input")
    func healRoutesThroughLayoutInput() throws {
        let source = try SourceScan.functionBody(
            of: "healSessionWeights",
            in: "KiwiCore+WeightHeal.swift",
            under: "Commands"
        )
        #expect(source.contains("tiler.layoutInput("))
        #expect(!source.contains("settings.context("))
        #expect(!source.contains("probesBeyondBounds ="))
    }

    /// The cap a spawn spills on and a Track entry seeds with is
    /// the render's input laid out as Track (#4017): placed as it
    /// is now, a tiling-off Space reads as Floating and a Space
    /// entering Track as the layout it leaves.
    /// `TrackCapacityModeTests` holds the behaviour.
    @Test("The track capacity reads the render's input as Track")
    func capacityLaysOutTrack() throws {
        let source = try SourceScan.functionBody(
            of: "trackCapacity",
            in: "TilingEngine+TrackCapacity.swift",
            under: "Tiling"
        )
        let flat = source.filter { !$0.isWhitespace }
        #expect(flat.contains("layoutInput("))
        #expect(flat.contains("mode:.track"))
        #expect(!flat.contains("settings.context("))
    }

    @Test("The track heal floors at the setting, never a learned one")
    func trackHealFloorsAtTheSetting() throws {
        let source = try SourceScan.functionBody(
            of: "healTrackFloors",
            in: "KiwiCore+FloorHeal.swift",
            under: "Commands"
        )
        // The floors binding IS the setting, whatever route a
        // learned floor could come by.
        let flat = source.filter { !$0.isWhitespace }
        #expect(
            flat.contains(
                "letfloors=ranges.map{_in"
                    + "Double(context.minWindowSize.along("
                    + "horizontal:vertical))}"
            )
        )
        #expect(!source.contains("learnedFloor("))
        #expect(!source.contains("plateFloor("))
    }

    @Test("The pass flag has one writer and the heal runs inside it")
    func forcedPassHasOneWriter() throws {
        let door = try SourceScan.functionBody(
            of: "withForcedPass",
            in: "TilingEngine+SizeBounds.swift",
            under: "Tiling"
        )
        #expect(door.contains("probeBeyondBoundsPass = force"))
        let writes = try coreWideCount(
            of: "probeBeyondBoundsPass = "
        )
        // The door's set and its restore, nowhere else.
        #expect(writes == 2)
        let retile = try SourceScan.functionBody(
            of: "retile",
            in: "KiwiCore+Retile.swift",
            under: "App"
        )
        // Inside the door's own block, not merely somewhere in
        // the body — one line above the brace is the regression.
        let characters = Array(retile)
        let opener = Array("withForcedPass(pass.probes) {")
        let start = try #require(
            (0...(characters.count - opener.count)).first {
                Array(characters[$0..<($0 + opener.count)])
                    == opener
            }
        )
        var cursor = start + opener.count - 1
        let block = try #require(
            SourceScan.balanced(
                characters,
                from: &cursor,
                open: "{",
                close: "}"
            )
        )
        #expect(block.contains("healTrackSessionWeights()"))
    }

    private func coreWideCount(
        of needle: String,
        _ path: StaticString = #filePath
    ) throws -> Int {
        let root = SourceScan.repoRoot(from: "\(path)")
            .appendingPathComponent("Sources/KiwiDeskCore")
        var count = 0
        for url in try SourceScan.censusSources(under: root) {
            let text = try String(contentsOf: url, encoding: .utf8)
            // Assignments only — the property's own declaration
            // is not a write.
            count +=
                text.split(separator: "\n").filter {
                    $0.contains(needle)
                        && !$0.contains("var probeBeyondBoundsPass")
                }.count
        }
        return count
    }
}
