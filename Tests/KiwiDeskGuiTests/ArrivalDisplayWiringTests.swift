import Foundation
import Testing

/// The production half of the cross-screen arrival rule (#1010),
/// which no behavior suite can red on.
///
/// `ArrivalScreenHomeTests` drives `StateCoordinator` directly:
/// it SETS `arrivalDisplay` and asserts what the fold does with
/// it. That is the whole pure half, and it stays green with the
/// app's own write deleted — proven, not assumed: replacing the
/// write with `state.arrivalDisplay = nil` left all 3907 tests
/// passing (guard-prover, 2026-08-25) while the shipped fix was
/// completely inert. "The fold reads the seam" and "the app
/// fills the seam" are two claims; this suite is the second
/// one's net.
///
/// It cannot be a behavior test at any altitude: the write reads
/// `NSScreen` through a static (`TilingEngine.screen`), so a
/// headless `handle(…)` resolves the host's real screens rather
/// than an injected seam — the #531 lesson, one level up.
///
/// Three things are pinned, and the ORDER is one of them: the
/// write, staged in `stageArrival` (#4017), must precede
/// `state.apply(event)`, because the fold
/// consumes the value while folding that same event. A write
/// moved below the apply compiles, keeps every unit test green,
/// and re-homes the NEXT arrival by the previous one's screen.
///
/// Here rather than beside the Core suites because `SourceScan`
/// lives in this target and scans both trees (AGENTS.md §1).
///
/// Known limit, stated rather than denied (the #635 practice):
/// anchored substrings over comment-stripped source, scoped to
/// the arm under test rather than read against the whole file —
/// a needle satisfied by some other site is the `workflowStep`
/// lesson. Deletion and reordering are what these red on, which
/// is the real failure mode.
@Suite("Arrival display wiring (#1010)", .tags(.census))
struct ArrivalDisplayWiringTests {
    private func source(_ file: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/App/\(file)")
        let text = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        // Fail-shut on the scan itself: an empty read finds no
        // anchor, and the require says so out loud rather than
        // passing for having looked at nothing.
        try #require(!text.isEmpty)
        return text
    }

    /// The staging that mirrors per-arrival inputs in.
    private func stage() throws -> String {
        try SourceScan.functionBody(
            of: "stageArrival",
            in: "KiwiCore+ArrivalStage.swift",
            under: "App"
        )
    }

    @Test("the arrival's screen is resolved in the staging")
    func theArmWritesTheDisplay() throws {
        let arm = try stage()
        #expect(arm.contains("state.arrivalDisplay ="))
        // Through the seam that owns the AX/AppKit y-flip, and
        // off the ARRIVING window's frame through the one door that
        // answers a stale AX frame (#3052) — a comparison spelled by
        // hand here is silently wrong on a screen at a negative y,
        // which is the topology that needs it.
        // The frame is read ONCE, so the screen and the area (#3517)
        // answer for the same reading.
        #expect(arm.contains("let arrival = arrivalFrame(of: window)"))
        #expect(arm.contains("TilingEngine.screen(containing: arrival)"))
        #expect(arm.contains("areaPlacement(holding: arrival)"))
        #expect(arm.occurrences(of: "arrivalFrame(of:") == 1)
    }

    @Test("nothing else in the files writes the seam")
    func theWriteIsSingle() throws {
        let stage = try source("KiwiCore+ArrivalStage.swift")
        let events = try source("KiwiCore+Events.swift")
        #expect(stage.occurrences(of: "state.arrivalDisplay =") == 1)
        #expect(events.occurrences(of: "state.arrivalDisplay =") == 0)
    }

    /// The staging runs in `handle`'s created arm, ahead of the
    /// fold that consumes it, and nowhere else in Core.
    @Test("the staging precedes the fold that consumes it")
    func theWritePrecedesTheApply() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var calls: [String: Int] = [:]
        for url in try SourceScan.censusSources(under: root) {
            let hits = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            ).occurrences(of: "stageArrival(for:")
            if hits > 0 { calls[url.lastPathComponent] = hits }
        }
        // The call alone: the declaration spells `for window`.
        #expect(calls == ["KiwiCore+Events.swift": 1])
        let text = try source("KiwiCore+Events.swift")
        let flat = text.filter { !$0.isWhitespace }
        let call = try #require(
            flat.range(
                of: "ifcase.windowCreated(letwindow)=event{"
                    + "stageArrival(for:window)}"
            )
        )
        let apply = try #require(
            flat.range(of: "leteffects=state.apply(event)")
        )
        #expect(call.upperBound < apply.lowerBound)
    }
}
