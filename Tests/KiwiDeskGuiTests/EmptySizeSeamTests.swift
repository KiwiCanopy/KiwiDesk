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
            try callers(" endEmptySizes(of:") == [
                // A move to another Space, by a command or a drag.
                "KiwiCore+SpaceCommands.swift": 1,
                "KiwiCore+DragRelocate.swift": 1,
            ]
        )
        #expect(
            try callers("endEmptySizes(leaving:") == [
                // Released from the pocket.
                "KiwiCore+PocketWindow.swift": 1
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
                "KiwiCore+StackCommands.swift": 2
            ]
        )
        #expect(
            try callers("endSizesOfMergedTracks(") == [
                "KiwiCore+LayoutHistory.swift": 1
            ]
        )
    }
}
