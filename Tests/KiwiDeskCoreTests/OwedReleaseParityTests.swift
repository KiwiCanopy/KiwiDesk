import Foundation
import Testing

@testable import KiwiDeskCore

/// The gate's release replays a held pass field by field into
/// `KiwiCore.retile`, so a field `MotionGate.Owed` gains and the
/// release forgets is dropped on every held pass, with every
/// `merged` test still green (#3809 review: `userResized`). Reads
/// `Owed`'s fields by reflection and requires each in the release.
@Suite("Held pass release parity (#3809)")
struct OwedReleaseParityTests {
    @Test("The release replays every field of a held pass")
    func releaseNamesEveryField() throws {
        let owed = MotionGate.Owed(
            animated: nil,
            pass: .event,
            sizing: .mayInstantSize
        )
        let fields = Mirror(reflecting: owed).children
            .compactMap(\.label)
        #expect(fields.count >= 6)
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent(
                "Sources/KiwiDeskCore/App/KiwiCore+MotionCause.swift"
            )
        let source = try String(contentsOf: url, encoding: .utf8)
        let start = try #require(
            source.range(of: "motionGate.release = {")
        )
        let end = try #require(
            source.range(
                of: "tiledPlaneCameToRest",
                range: start.upperBound..<source.endIndex
            )
        )
        let release = source[start.upperBound..<end.lowerBound]
        for field in fields {
            #expect(
                release.contains("owed.\(field)"),
                "release drops \(field)"
            )
        }
    }
}
