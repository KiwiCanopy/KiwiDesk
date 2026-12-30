import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The numbers Settings gives new Spaces, and a lineup saved with
/// the Spaces it brings (#4152 ▸ lane 8).
@Suite("New Spaces from Settings (#4152)")
@MainActor
struct NewSpaceNumberTests {
    @Test("numbers skip the draft's names and each other")
    func skipsNames() {
        let core = makeTestCore()
        core.initDeclaredSpaces = ["4"]
        let names: [SpaceID] = ["1", "2", "Work"]
        #expect(
            core.freeSpaceNumbers(3, besides: names, live: false)
                == ["3", "5", "6"]
        )
        #expect(core.freeSpaceNumbers(0, besides: names, live: true).isEmpty)
    }

    @Test("a live draft avoids every name a mint avoids")
    func liveAvoidsTheMints() {
        let core = makeTestCore()
        for id in ["1", "2", "3"] as [SpaceID] {
            core.state.workspaces.ensureSpace(id)
        }
        let next = core.mintedSpaceNumber()
        #expect(core.freeSpaceNumbers(1, besides: [], live: true) == [next])
        #expect(core.freeSpaceNumbers(1, besides: [], live: false) == ["1"])
    }

    /// The profile has no setup for the connected screen: the Save
    /// gives it one, and the new Spaces keep their areas.
    @Test("a Save keeps the lineup, its Spaces and their pins")
    func saveOnUnknownScreens() throws {
        let core = makeTestCore()
        core.onLog = { _ in }
        let wide = Display(
            id: DisplayID(900_822),
            name: "Wide",
            frame: CGRect(x: 0, y: 0, width: 3440, height: 1440)
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([wide]))
        try core.profiles.write(
            Profile(
                name: "Desk",
                monitorSets: [
                    MonitorSet(monitors: ["A:100x100", "B:100x100"])
                ],
                spaces: ["1"],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        try core.loadProfile(named: "Desk")
        let left = try #require(ScreenSlotKey(count: 1, number: 1))
        let right = try #require(
            ScreenSlotKey(count: 1, number: 1, areaID: 1)
        )
        let split = try #require(
            ScreenSplit.whole(width: 3440, height: 1440)
                .splitting(0, .sideBySide)
        )
        var config = core.loadGuiConfig()
        config.settings.displayAreas = [
            "1/1": ScreenShares(split, width: 3440, height: 1440)
        ]
        let lineup = try #require(
            Lineup(name: "1", count: 1, cells: [left: "7", right: "8"])
        )
        config.apply(
            .addLineup(
                lineup,
                spaces: [("7", left), ("8", right)].map { id, slot in
                    .init(
                        id,
                        AddedSpace(
                            after: config.spaces.last,
                            mode: .bsp,
                            pin: slot,
                            icon: nil
                        )
                    )
                }
            )
        )
        try core.commitDraft(
            config,
            toProfile: "Desk",
            applyingModesFor: [],
            liveRenames: [:]
        )
        let saved = try core.profiles.read(name: "Desk")
        #expect(Set(saved.spaces).isSuperset(of: ["7", "8"]))
        #expect(saved.lineups == [lineup])
        let pins = saved.spaceMonitorMap.view(count: 1)
        #expect(pins["7"] == left)
        #expect(pins["8"] == right)
    }
}
