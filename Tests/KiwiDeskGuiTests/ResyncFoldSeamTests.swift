import Foundation
import Testing

/// The re-sync fold's wirings no unit test reaches: the
/// notification handler that runs a Desktop switch's re-sync is
/// private to the event loop, one app's reconcile applies behind
/// an off-main read (#4017), and the Settings refresh rides a
/// workspace notification no fixture posts. `ResyncFoldTests`
/// holds what the fold does; this holds that both still take it,
/// and that Settings re-renders after the switch's turn rather
/// than inside it. Each needle is pinned by exact count to its
/// file: a second fold site is harmless, zero is the lag back.
@Suite("A re-sync stays folded", .tags(.census))
struct ResyncFoldSeamTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// needle → (tree, the file that carries it, how often).
    private static let wirings: [(String, String, [String: Int])] = [
        // The switch's batch applies its reads through the seam
        // (#2347).
        (
            "foldsResync(.desktopResync) {",
            "Sources/KiwiDeskCore", ["EventLoop+SwitchReconcile.swift": 1]
        ),
        // One app's reconcile applies its read through it too
        // (#4017, V1-13), and its quit closes its windows in it
        // (#4433).
        (
            "foldsResync(.reconcile) {",
            "Sources/KiwiDeskCore",
            [
                "EventLoop+AppObservation.swift": 1,
                "EventLoop+ReconcileOffMain.swift": 1,
            ]
        ),
        // Bootstrap wires the seam to the fold.
        (
            "self.foldingResync(kind, body)",
            "Sources/KiwiDeskCore", ["KiwiCore+Bootstrap.swift": 1]
        ),
        // The event retile asks the fold before it retiles.
        (
            "eventRetile(",
            "Sources/KiwiDeskCore",
            ["KiwiCore+Events.swift": 1, "KiwiCore+ResyncFold.swift": 1]
        ),
        (
            "!foldIntoResync(",
            "Sources/KiwiDeskCore", ["KiwiCore+ResyncFold.swift": 1]
        ),
        // The close-return's track arm and a new window's scrolling
        // arm (#3024) wait for the fold's one pass; the raise is a
        // debt of the fold (`closeReturnWorkIsInsideTheWait`).
        (
            "afterResync { [self] in",
            "Sources/KiwiDeskCore",
            [
                "KiwiCore+CloseReturn.swift": 1,
                "KiwiCore+ScrollingRestore.swift": 1,
            ]
        ),
    ]

    @Test("each wiring exists exactly once, in its own file")
    func wiringsAreSingular() throws {
        for (needle, tree, files) in Self.wirings {
            let sites = try SourceScan.identifierSites(
                of: needle,
                under: Self.root.appendingPathComponent(tree)
            )
            let found = Dictionary(
                grouping: sites,
                by: { $0.file.lastPathComponent }
            ).mapValues(\.count)
            #expect(
                found == files,
                """
                expected `\(needle)` in \(files), found: \
                \(sites.map(\.site).joined(separator: ", "))
                """
            )
        }
    }

    /// Comment-free source with every whitespace dropped, so a
    /// needle pins what a closure CONTAINS, not only that one
    /// exists beside the call.
    private static func squeezed(_ path: String) throws -> String {
        let url = root.appendingPathComponent(path)
        return SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        .filter { !$0.isWhitespace }
    }

    @Test("the close-return raise and track arm sit inside the wait")
    func closeReturnWorkIsInsideTheWait() throws {
        let source = try Self.squeezed(
            "Sources/KiwiDeskCore/App/KiwiCore+CloseReturn.swift"
        )
        #expect(source.contains("oweCloseReturn(facts)"))
        // The pick is made when it is paid, never handed in (#4433).
        #expect(
            source.contains(
                "funcreturnFocus(_debt:CloseReturnDebt)->Bool{"
                    + "guardletnext=closeReturnPick(owed:debt.owedSpace),"
            )
        )
        let debts = try Self.squeezed(
            "Sources/KiwiDeskCore/App/KiwiCore+CloseReturnDebt.swift"
        )
        #expect(
            debts.contains(
                "ifresyncFold!=nil{resyncFold?.closeReturns.note(debt)}"
            )
        )
        #expect(
            source.contains(
                "afterResync{[self]in"
                    + "scheduleTrackZOrderRestoreIfOverflowing()}"
            )
        )
    }

    /// The fold wraps the reconcile itself, not a call beside it
    /// (#4017).
    @Test("one app's reconcile applies inside its fold")
    func reconcileIsInsideTheFold() throws {
        let source = try Self.squeezed(
            "Sources/KiwiDeskCore/Events/EventLoop+ReconcileOffMain.swift"
        )
        #expect(
            source.contains(
                "foldsResync(.reconcile){answered=reconcile(pid:pid,"
            )
        )
    }

    /// The app's own event is inside too: it retiles as each close
    /// does (#4433).
    @Test("a quit closes its windows and ends the app inside one fold")
    func quitIsInsideTheFold() throws {
        let source = try Self.squeezed(
            "Sources/KiwiDeskCore/Events/EventLoop+AppObservation.swift"
        )
        #expect(
            source.contains(
                "foldsResync(.reconcile){detach(pid:pid,as:.exited)"
                    + "onEvent(.appTerminated(pid:pid))}"
            )
        )
    }

    /// The arrival's arm plans off the fold's one pass (#3024).
    @Test("a new window's scrolling arm sits inside the wait")
    func arrivalArmIsInsideTheWait() throws {
        let source = try Self.squeezed(
            "Sources/KiwiDeskCore/Commands/"
                + "KiwiCore+ScrollingRestore.swift"
        )
        #expect(
            source.contains(
                "return{[self]inafterResync{[self]in"
                    + "armArrivalScrollMove("
            )
        )
    }

    /// The topology refresh is hopped to the next main turn, so
    /// the re-render it starts never joins the switch's turn.
    @Test("Settings refreshes after the switch's turn")
    func settingsRefreshIsDeferred() throws {
        let source = try Self.squeezed(
            "Sources/KiwiDesk/Settings/"
                + "SettingsWindowController+Topology.swift"
        )
        #expect(
            source.contains(
                "DispatchQueue.main.async{MainActor.assumeIsolated"
                    + "{self?.refreshProfiles()}}"
            )
        )
        #expect(
            source.components(separatedBy: "self?.refreshProfiles()")
                .count == 2
        )
    }
}
