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

    /// The #677 bound placement re-runs the engine after the main
    /// pass (#3997 review): each engine call forwards the pass's
    /// own requests, or the placement's writes drop them.
    @Test("Every engine pass in retile forwards the pass's requests")
    func everyEnginePassForwards() throws {
        let source = try slice(
            "App/KiwiCore+Retile.swift",
            from: "if paying {",
            // The declaration after `retile`, which ends it.
            to: "func repaintBarsAndFloatNet("
        )
        let calls = source.components(separatedBy: "tiler.retile(")
            .dropFirst()
            .map { $0.components(separatedBy: ")\n").first ?? "" }
        #expect(calls.count >= 2)
        for (index, call) in calls.enumerated() {
            for field in ["stateChange", "userResized", "latestWins"] {
                #expect(
                    call.contains("\(field): \(field)"),
                    "engine pass \(index) drops \(field)"
                )
            }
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
