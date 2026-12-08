import Foundation
import Testing

@testable import KiwiDeskCore

/// `MotionGate.Owed` is copied field by field where a pass is
/// asked, merged, run and released, and each field defaults, so a
/// field one copy forgets compiles and is dropped there (#3809
/// review: the release lost `userResized`). Reads `Owed`'s fields
/// by reflection and requires each in every copy. The engine
/// forwarding is `FollowWindowCensusTests`' for `userResized`.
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
        for field in fields {
            #expect(
                try slice(
                    "App/KiwiCore+MotionCause.swift",
                    from: "motionGate.release = {",
                    to: "tiledPlaneCameToRest"
                )
                .contains("owed.\(field)"),
                "release drops \(field)"
            )
            #expect(
                try slice(
                    "Tiling/MotionGate.swift",
                    from: "func merged(with newer: Owed)",
                    to: "private static func rank"
                )
                .contains("newer.\(field)"),
                "merged drops \(field)"
            )
            #expect(
                try slice(
                    "App/KiwiCore+Retile.swift",
                    from: "let asked = MotionGate.Owed(",
                    to: "let paying"
                )
                .contains("\(field):"),
                "retile's ask drops \(field)"
            )
            #expect(
                try slice(
                    "App/KiwiCore+Retile.swift",
                    from: "if paying {",
                    to: "let finish"
                )
                .contains("run.\(field)"),
                "the run drops \(field)"
            )
        }
    }

    /// The text of `file` between `start` and the next `end`.
    private func slice(
        _ file: String,
        from start: String,
        to end: String
    ) throws -> Substring {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/KiwiDeskCore/" + file)
        let source = try String(contentsOf: url, encoding: .utf8)
        let head = try #require(source.range(of: start))
        let tail = try #require(
            source.range(
                of: end,
                range: head.upperBound..<source.endIndex
            )
        )
        return source[head.upperBound..<tail.lowerBound]
    }
}
