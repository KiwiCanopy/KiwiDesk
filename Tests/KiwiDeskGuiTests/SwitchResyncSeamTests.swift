import Foundation
import Testing

/// The Desktop switch's wirings no unit test reaches: the
/// notification handler that runs the re-sync is private to the
/// event loop, and the Settings refresh rides a workspace
/// notification no fixture posts. `SwitchResyncFoldTests` holds
/// what the fold does; this holds that the switch still takes it,
/// and that Settings re-renders after the switch's turn rather
/// than inside it. Each needle is pinned by exact count to its
/// file: a second fold site is harmless, zero is the lag back.
@Suite("The Desktop switch's re-sync stays folded", .tags(.census))
struct SwitchResyncSeamTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// needle → (tree, the file that carries it, how often).
    private static let wirings: [(String, String, [String: Int])] = [
        // The switch's batch applies its reads through the seam
        // (#2347).
        (
            "foldsSwitchResync {",
            "Sources/KiwiDeskCore", ["EventLoop+SwitchReconcile.swift": 1]
        ),
        // Bootstrap wires the seam to the fold.
        (
            "self.foldingSwitchResync(body)",
            "Sources/KiwiDeskCore", ["KiwiCore+Bootstrap.swift": 1]
        ),
        // The event retile asks the fold before it retiles.
        (
            "!foldIntoSwitchResync()",
            "Sources/KiwiDeskCore", ["KiwiCore+Events.swift": 1]
        ),
        // The close-return raise, its track arm and a new window's
        // scrolling arm (#3024) wait for the fold's one pass.
        (
            "afterSwitchResync { [self] in",
            "Sources/KiwiDeskCore",
            [
                "KiwiCore+CloseReturn.swift": 2,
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
        let raise = [
            "afterSwitchResync{[self]iniflet",
            "owedSpace=facts.owedSpace{takeBack(facts.ownSwitch)",
            "followSwitch(to:owedSpace,focusing:next,",
            "byUser:false)}",
            "else{focusWindow(next,warp:true)}",
            "armCloseReturnRestack(to:next,",
            "fromRemovedSlot:removedSlot)}",
        ].joined()
        #expect(source.contains(raise))
        #expect(
            source.contains(
                "afterSwitchResync{[self]in"
                    + "scheduleTrackZOrderRestoreIfOverflowing()}"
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
                "return{[self]inafterSwitchResync{[self]in"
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
