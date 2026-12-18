import Foundation
import Testing

/// The wirings no behaviour suite sees go missing (#3847): an app
/// brought forward past the recording door reads as the user's ⌘Tab,
/// and a new closing re-assert that asks nothing takes it back.
@Suite("Raise hand-back wiring (#3847)", .tags(.census))
struct RaiseHandBackSeamTests {
    private static let home = "KiwiCore+RaiseHandBack.swift"

    @Test("An app comes forward without a raise through one door")
    func activationHasOneDoor() throws {
        #expect(
            try files(spelling: "openOrFocus.activate(") == [Self.home: 1]
        )
        #expect(try files(spelling: ", .reopen)") == [Self.home: 1])
        let yield = try SourceScan.functionBody(
            of: "activateGated",
            in: "KiwiCore+DesktopYield.swift",
            under: "Commands"
        )
        let note = try #require(yield.range(of: "noteDesktopActivation("))
        let go = try #require(yield.range(of: "finder.activate()"))
        #expect(note.lowerBound < go.lowerBound)
    }

    /// A distrust that writes the trackers and raises beside the door
    /// can re-assert the anchor without asking for a newer key (#3857).
    @Test("A distrust puts the focus back through one door")
    func reassertHasOneDoor() throws {
        let door = "KiwiCore+RaiseHandBack+Restore.swift"
        #expect(
            try files(spelling: "reassertOverReport(") == [
                door: 1,
                "KiwiCore+PlacementBounce.swift": 1,
                "KiwiCore+FocusEvents.swift": 1,
            ]
        )
        #expect(try files(spelling: "refocusTrackers(") == [door: 2])
    }

    /// A third caller brings a closer `closersAsk` does not read.
    @Test("Two closers end a raise sequence")
    func sequenceHasTwoCallers() throws {
        #expect(
            try files(spelling: "performZOrderSequence(") == [
                "KiwiCore+ZOrderSequence.swift": 1,
                "KiwiCore+ZOrder.swift": 1,
                "KiwiCore+ZOrderFloats.swift": 1,
            ]
        )
    }

    /// The window is named with no ledger entry, so a second writer
    /// would hand the key to a window the user never took.
    @Test("The focus report alone records a newer key")
    func reportRecordsTheKey() throws {
        #expect(
            try files(spelling: "noteNewerKey(") == [
                Self.home: 1, "KiwiCore+FocusEvents.swift": 1,
            ]
        )
    }

    /// `focus(` counts, so a forgotten caller is safe; these do not.
    @Test("Each uncounted writer of `lastFocused` is named")
    func uncountedKeyWriters() throws {
        let manager = "WorkspaceManager.swift"
        #expect(
            try files(spelling: "reportFocus(") == [
                manager: 2, "StateCoordinator.swift": 1,
            ]
        )
        #expect(
            try files(spelling: "workspaces.restore(") == [
                Self.home: 2,
                // A newer key named over an undone report (#3857).
                "KiwiCore+RaiseHandBack+Restore.swift": 1,
                // A report ahead of the close undone (#3932).
                "EmptiedSpace.swift": 1,
            ]
        )
        #expect(
            try files(spelling: "restoreFocusTrackers(") == [
                manager: 1, "KiwiCore+HeldSpaceFocus.swift": 1,
                "KiwiCore+ProfileSpaces.swift": 1,
            ]
        )
        #expect(try files(spelling: "lastFocused = ")[manager] == 6)
    }

    /// The re-assert names itself, so it keeps the anchor's focus
    /// moment rather than restarting it (#3859).
    @Test(
        "Each closing re-assert asks before it focuses",
        arguments: [
            ("landFloatRaise", "KiwiCore+ZOrderFloats.swift"),
            ("raiseSequentially", "KiwiCore+ZOrder.swift"),
        ]
    )
    func closersAsk(function: String, file: String) throws {
        let body = try SourceScan.functionBody(
            of: function,
            in: file,
            under: "Commands"
        )
        let ask = try #require(body.range(of: "raiseHandsBack(to: focused)"))
        let focus = try #require(body.range(of: "focusWindow("))
        #expect(ask.lowerBound < focus.lowerBound)
        // The flag inside that call, not a later one.
        let call = body[focus.upperBound...].prefix { $0 != ")" }
        #expect(call.contains("reasserting: true"))
    }

    private func files(spelling needle: String) throws -> [String: Int] {
        let core = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var found: [String: Int] = [:]
        for url in try SourceScan.censusSources(under: core) {
            let source = try SourceScan.strippedSource(at: url)
            let hits = source.components(separatedBy: needle).count - 1
            if hits > 0 { found[url.lastPathComponent] = hits }
        }
        return found
    }
}
