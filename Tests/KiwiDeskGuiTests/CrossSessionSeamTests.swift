import Foundation
import Testing

/// The seams the cross-session restore leans on (#1385), held over
/// Core's comment-stripped source: every membership add is
/// classified (a user filing must stamp the match through the one
/// seam, or the title pass may undo it), the restore policy is the
/// two title passes' alone, and every window-removal arm reports its departure
/// to the logout rollback. The census sees `workspaces.add(` only:
/// an order primitive inside `withSpace { … }` is review's.
@Suite("Cross-session seams (#1385)", .tags(.census))
struct CrossSessionSeamTests {
    private static let core = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDeskCore")

    /// File → (count, kind) of `workspaces.add(` call sites. A
    /// `user` site is the one stamping seam; every other kind is
    /// not a user filing and must not need the stamp.
    static let adds: [String: (Int, String)] = [
        "KiwiCore+SpaceCommands.swift":
            (5, "user — addFocusedToSpace, the one stamping seam"),
        "StateCoordinator+WindowCreated.swift":
            (4, "fold — an arrival's placement"),
        "StateSnapshot+Adopt.swift": (1, "restore — the replay's adopt"),
        "StateSnapshot+Pending.swift":
            (1, "restore — a tracked carried window seated (#3879)"),
        "KiwiCore+DragCrossing.swift":
            (1, "cancel — a crossing put back where it began"),
        "KiwiCore+DragEmptyZone.swift":
            (1, "probe — a what-if copy for the drop zone (#3582)"),
        "KiwiCore+ProfileSpaces.swift":
            (2, "bulk — a profile's Spaces re-filed"),
        "KiwiCore+HeldSpaces.swift":
            (1, "bulk — a held Space sent home"),
        "KiwiCore+Pocket.swift":
            (1, "quit — the pocketed window filed for the gather"),
    ]

    private func counts(of needle: String) throws -> [String: Int] {
        var found: [String: Int] = [:]
        for url in try SourceScan.censusSources(under: Self.core) {
            let text = try SourceScan.strippedSource(at: url)
            let n = text.occurrences(of: needle)
            if n > 0 { found[url.lastPathComponent] = n }
        }
        return found
    }

    @Test("every membership add is classified, and users stamp")
    func membershipAddsAreClassified() throws {
        let found = try counts(of: "workspaces.add(")
        #expect(found == Self.adds.mapValues(\.0))
        let stamps = try counts(of: "stampUserFiling(")
        #expect(
            stamps == [
                "KiwiCore+SpaceCommands.swift": 1,
                // The trade's two filings (#2509).
                "KiwiCore+MoveWindow.swift": 1,
                "StateCoordinator+SpaceMemory.swift": 1,
                // The pocket is a user's choice too (#4261).
                "StateCoordinator+Pocket.swift": 1,
            ]
        )
        let body = try SourceScan.functionBody(
            of: "addFocusedToSpace",
            in: "KiwiCore+SpaceCommands.swift",
            under: "Commands"
        )
        #expect(body.contains("if !restoring { state.stampUserFiling("))
        // A swap's trade is the other user filing (#2509): one
        // caller of the primitive, stamping both windows ahead.
        #expect(
            try counts(of: "workspaces.trade(")
                == ["KiwiCore+MoveWindow.swift": 1]
        )
        let trade = try SourceScan.functionBody(
            of: "fileTrade",
            in: "KiwiCore+MoveWindow.swift",
            under: "Commands"
        )
        let stamp = try #require(trade.range(of: "stampUserFiling("))
        let move = try #require(trade.range(of: "workspaces.trade("))
        #expect(stamp.lowerBound < move.lowerBound)
    }

    /// A `.restored` filing ranks into its slot at arrival
    /// (#3879), so it is written only where its slot is decided:
    /// `remember` and `refileAway`, which retire any older one,
    /// and the rename, which carries its own. The last two write
    /// through `SpaceMemory.moved(to:)`. It reads the spellings
    /// `] = .restored(` and `.moved(to: ` alone: an `updateValue`, a
    /// qualified `SpaceMemory.restored(` or a whole-memory carry (the
    /// rekey) is review's; `updateValue` and `merge` are held at zero.
    @Test("a restored filing has three writers")
    func restoredHasThreeWriters() throws {
        let found = try counts(of: "] = .restored(")
        #expect(found == ["StateCoordinator+SpaceMemory.swift": 1])
        #expect(
            try counts(of: ".moved(to: ") == [
                "StateCoordinator+SpaceMemory.swift": 2,
                // The pointer's own, no memory.
                "PointerRest.swift": 1,
            ]
        )
        #expect(try counts(of: "rememberedSpaces.updateValue(").isEmpty)
        #expect(try counts(of: "rememberedSpaces.merge(").isEmpty)
    }

    /// The cross-session title pass, a titled rule's late match
    /// (#3341) and the boot tail's unknown windows (#3852) file a
    /// window the user has not filed, so none stamps a user filing.
    @Test("the restore policy is the passes' no user drove")
    func restoringIsNoUserFiling() throws {
        let found = try counts(of: "restoring: true")
        #expect(
            found == [
                "KiwiCore+CrossSession.swift": 1,
                "KiwiCore+LateTitledRule.swift": 1,
                "KiwiCore+BootUnknownWindows.swift": 1,
            ]
        )
    }

    /// Each removal arm reaches the rollback's ledger: the gone
    /// handler (destroys, an app's exit among them since #4002) and
    /// the hide arm.
    @Test("every window-removal arm reports its departure")
    func removalArmsReportDepartures() throws {
        let found = try counts(of: "crash.noteDeparture(")
        #expect(
            found == [
                // The gone handler and the hide arm's handler.
                "KiwiCore+GoneReason.swift": 2
            ]
        )
        func source(_ path: String) throws -> String {
            try SourceScan.strippedSource(
                at: Self.core.appendingPathComponent(path)
            )
        }
        let events = try source("App/KiwiCore+Events.swift")
        let gone = try SourceScan.functionBody(
            of: "handleWindowGone",
            in: "KiwiCore+GoneReason.swift",
            under: "App"
        )
        #expect(gone.contains("crash.noteDeparture("))
        let hide = try #require(events.range(of: "case .windowHidden"))
        let next = try #require(
            events.range(
                of: "case .",
                range: hide.upperBound..<events.endIndex
            )
        )
        #expect(
            events[hide.upperBound..<next.lowerBound]
                .contains("handleWindowHidden(")
        )
        let hidden = try SourceScan.functionBody(
            of: "handleWindowHidden",
            in: "KiwiCore+GoneReason.swift",
            under: "App"
        )
        #expect(hidden.contains("crash.noteDeparture(closed: false)"))
        #expect(events.contains("goneReason = handleWindowGone("))
    }
}
