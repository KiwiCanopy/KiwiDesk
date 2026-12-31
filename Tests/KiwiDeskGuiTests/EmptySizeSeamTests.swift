import Foundation
import Testing

/// Who may end a Space's empty hand-set sizes (#4236). The check
/// runs where a window leaves for good or changes Space, never on a
/// layout pass, so a new caller adds itself here and says why. Fails
/// OPEN for a departure that forgets the door: that is review's.
@Suite("Empty size door (#4236)", .tags(.census))
struct EmptySizeSeamTests {
    private static let doors = [
        "KiwiCore+EmptySizes.swift", "KiwiCore+SizesLeft.swift",
    ]

    private func callers(_ needle: String) throws -> [String: Int] {
        let core = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var out: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: core) {
            let name = file.lastPathComponent
            guard !Self.doors.contains(name) else { continue }
            let hits = try SourceScan.strippedSource(at: file)
                .occurrences(of: needle)
            if hits > 0 { out[name] = hits }
        }
        return out
    }

    @Test("a window gone for good takes one door")
    func goneForGood() throws {
        #expect(
            try callers("endSizesLeft(") == [
                // A close, an app's exit, a close while away and a
                // restored filing given up.
                "KiwiCore+GoneReason.swift": 1,
                "KiwiCore+AppExit.swift": 1,
                "KiwiCore+AwayWindows.swift": 1,
                "KiwiCore+HeldSpaceBoot.swift": 1,
            ]
        )
    }

    @Test("a row is checked only where a window left it")
    func checkedRows() throws {
        #expect(
            try callers(" endEmptySizes(") == [
                // A move to another Space, by a command or a drag.
                "KiwiCore+SpaceCommands.swift": 1,
                "KiwiCore+DragRelocate.swift": 1,
                // Released from the pocket.
                "KiwiCore+PocketWindow.swift": 1,
                // The pure rule's own declaration.
                "HeldRow.swift": 1,
            ]
        )
        #expect(
            try callers("owedSizeChecks") == [
                // The store and its lifecycle door.
                "DesktopMemory.swift": 1,
                "DesktopMemory+SessionRatios.swift": 2,
            ]
        )
        #expect(
            try callers("emptyPocketSlot(") == [
                "KiwiCore+Pocket.swift": 1,
                "KiwiCore+PocketClaim.swift": 1,
            ]
        )
        #expect(
            try callers("payOwedSizeChecks(") == [
                // The pass after a switch or an apply, and each
                // departure.
                "KiwiCore+ApplySettlePass.swift": 1,
                "KiwiCore+Events.swift": 1,
                // Windows closed while away.
                "KiwiCore+AwayWindows.swift": 2,
            ]
        )
    }

    /// The raw drop checks nothing, so each caller but the helper in
    /// a door file says who does.
    @Test("a pocket slot is emptied where its row is checked")
    func emptiedSlots() throws {
        #expect(
            try callers("emptyPocket(") == [
                // A close: `endSizesLeft` after the records end.
                "KiwiCore+GoneReason.swift": 1,
                // An app's exit, read ahead by `goneAtExit`.
                "StateCoordinator.swift": 1,
                // `forgetGoneForGood`: that exit, and a close while
                // away, which reads the slot first.
                "StateCoordinator+SpaceMemory.swift": 1,
                // A minimize, which files a place in the row instead.
                "StateCoordinator+WindowDestroyed.swift": 1,
                // Its declaration, and the release its verb checks.
                "StateCoordinator+Pocket.swift": 2,
            ]
        )
    }

    @Test("a Desktop move is noted by its verbs and paid on sight")
    func desktopMoves() throws {
        #expect(
            try callers("noteSizesLeft(") == [
                "KiwiCore+DesktopMove.swift": 1,
                "KiwiCore+DesktopMoveAway.swift": 1,
            ]
        )
        #expect(
            try callers("paySizesLeft(") == [
                // The departure and each census.
                "KiwiCore+AwayWindows.swift": 2
            ]
        )
        #expect(
            try callers("settleSizesLeft(") == [
                "KiwiCore+Events.swift": 1
            ]
        )
    }

    @Test("a side emptied with no departure is checked by its act")
    func actsWithoutDeparture() throws {
        #expect(
            try callers("settingMasterCount") == [
                "KiwiCore+StackCommands.swift": 2,
                // `reset_space_overrides` drops a Space's own count.
                "KiwiCore+ArrangementCommands.swift": 1,
                // A revert can put another count back.
                "KiwiCore+RevertSettings.swift": 1,
                // A Settings Save's whole settings.
                "KiwiCore+GuiConfig.swift": 1,
            ]
        )
        #expect(
            try callers("installSettings(") == [
                // A profile and a Standard, applied again.
                "KiwiCore+ProfileResolution.swift": 2
            ]
        )
        #expect(
            try callers("endSizesOfMergedTracks(") == [
                "KiwiCore+LayoutHistory.swift": 1
            ]
        )
    }

    /// Whole settings can carry a new master count, so a writer goes
    /// through a door or says here why it needs none. Residue: an
    /// `inout` pass of `&tiler.settings` is not matched.
    @Test("whole settings are written through a door or listed")
    func wholeSettingsWriters() throws {
        let core = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var writers: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: core) {
            let name = file.lastPathComponent
            guard !Self.doors.contains(name) else { continue }
            // Squashed, so a wrapped assignment counts too.
            let source = try SourceScan.strippedSource(at: file)
                .filter { !$0.isWhitespace }
            let hits =
                source.occurrences(of: "tiler.settings=")
                - source.occurrences(of: "tiler.settings==")
            if hits > 0 { writers[name] = hits }
        }
        #expect(
            writers == [
                // Each inside `settingMasterCount`.
                "KiwiCore+ArrangementCommands.swift": 1,
                "KiwiCore+GuiConfig.swift": 1,
                "KiwiCore+RevertSettings.swift": 1,
                // The reload that follows drops every size.
                "KiwiCore+Reset.swift": 1,
                // Screen areas, and a look, carry no master count.
                "KiwiCore+LookCommands.swift": 1,
                "KiwiCore+ScreenAreas.swift": 1,
                "KiwiCore+SharedLookWrite.swift": 1,
            ]
        )
    }
}
