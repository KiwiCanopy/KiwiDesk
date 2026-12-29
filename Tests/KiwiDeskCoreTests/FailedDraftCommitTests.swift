import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A renumber moves the screens' splits, and rebuilding a split sends
/// the Spaces of a vanished area to area 0, so a Save that cannot
/// write must not reach it (#4072).
@Suite("A failed draft commit leaves the screens alone (#4072)", .serialized)
@MainActor
struct FailedDraftCommitTests {
    private let left = Display(
        id: DisplayID(900_721),
        name: "Left",
        frame: CGRect(x: 0, y: 0, width: 3440, height: 1440)
    )
    private let right = Display(
        id: DisplayID(900_722),
        name: "Right",
        frame: CGRect(x: 3440, y: 0, width: 3440, height: 1440)
    )

    /// "Desk" runs with Screen 1 split and Space 2 in its second area.
    private func split() throws -> KiwiCore {
        let core = makeTestCore()
        core.onLog = { _ in }
        core.handle(.displaysChanged([left, right]))
        try core.profiles.save(
            Profile(
                name: "Desk",
                monitorSets: [
                    MonitorSet(
                        monitors: [left.fingerprint, right.fingerprint]
                    )
                ],
                spaces: ["1", "2", "3"],
                spaceModes: ["1": .bsp, "2": .bsp, "3": .bsp],
                settings: TilingSettings()
            )
        )
        core.tiler.settings.displayAreas.store(
            ScreenSplit.whole(width: 3440, height: 1440)
                .splitting(0, .sideBySide),
            on: left.fingerprint,
            order: core.liveScreenOrder
        )
        let areas = core.state.workspaces.placements(of: left.id)
        try #require(areas.count == 2)
        core.state.workspaces.assign("1", to: areas[0].id)
        core.state.workspaces.assign("2", to: areas[1].id)
        core.state.workspaces.assign("3", to: right.id)
        return core
    }

    private func permit(_ core: KiwiCore, _ mode: Int) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: mode],
            ofItemAtPath: core.profiles.directory.path
        )
    }

    @Test("a renumber that could not be written moves no Space")
    func renumberKeepsTheAreas() throws {
        let core = try split()
        var config = core.guiConfigSeed()
        let gap = config.settings.gapsGlobal.outer.top
        config.settings.gapsGlobal.outer.top = gap + 3
        let order = core.liveScreenOrder
        let placed = core.state.workspaces.placement(of: "2")
        let swapped = ScreenOrder([right.fingerprint, left.fingerprint])
        try #require(order != swapped)
        try permit(core, 0o555)
        defer { try? permit(core, 0o755) }

        #expect(throws: (any Error).self) {
            try core.commitDraft(
                config,
                toProfile: "Desk",
                applyingModesFor: [],
                screenOrder: swapped,
                liveRenames: [:]
            )
        }

        #expect(core.state.workspaces.placement(of: "2") == placed)
        #expect(core.state.workspaces.placements(of: left.id).count == 2)
        #expect(core.state.workspaces.placements(of: right.id).count == 1)
        #expect(core.sessionScreenOrder == nil)
        #expect(core.liveScreenOrder == order)
        #expect(core.tiler.settings.gapsGlobal.outer.top == gap)

        try permit(core, 0o755)
        try core.commitDraft(
            config,
            toProfile: "Desk",
            applyingModesFor: [],
            screenOrder: swapped,
            liveRenames: [:]
        )

        // Read here, since a Settings Save's gui.json reload applies
        // the stored file again and would hide a skipped apply.
        #expect(core.tiler.settings.gapsGlobal.outer.top == gap + 3)
        // Screen 1's split follows the number to the other screen.
        #expect(core.liveScreenOrder == swapped)
        #expect(core.state.workspaces.placements(of: left.id).count == 1)
        #expect(core.state.workspaces.placements(of: right.id).count == 2)
    }
}
