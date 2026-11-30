import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Save's draft holds one screen count's pins, so the Space it
/// removed must not come back by another count's (#3644, #68).
@Suite("A Save drops an unlisted Space's pins at every count")
@MainActor
struct SaveUnpinsUnlistedTests {
    /// "Desk" on one screen and on two, Space 2 pinned at both.
    private func desk() -> Profile {
        var pins = ScreenPins()
        let two = SpaceID("2")
        if let one = ScreenSlotKey(count: 1, number: 1),
            let second = ScreenSlotKey(count: 2, number: 2)
        {
            pins.pin(two, to: one)
            pins.pin(two, to: second)
        }
        return Profile(
            name: "Desk",
            monitorSets: [
                MonitorSet(monitors: ["A:100x100"]),
                MonitorSet(monitors: ["A:100x100", "B:100x100"]),
            ],
            spaceMonitorMap: pins,
            spaces: [SpaceID("1"), two],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    @Test("a stored-profile Save drops a removed Space's pins")
    func storedSaveUnpins() throws {
        let core = makeTestCore()
        try core.profiles.save(desk())
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        try core.overwriteProfile(
            named: "Desk",
            with: config,
            writingRules: false
        )
        let saved = try core.profiles.read(name: "Desk")
        #expect(!saved.declaredSpaces.contains(SpaceID("2")))
        #expect(saved.spaceMonitorMap.isEmpty)
    }

    /// The live Save and `save_profile` take `persistProfile`, which
    /// lists the live Spaces: Space 2 is not live, so its pin at two
    /// screens goes with it.
    @Test("a live Save drops an unlisted Space's pins")
    func liveSaveUnpins() throws {
        let core = makeTestCore()
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(900_644),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
        try core.profiles.save(desk())
        #expect(
            !core.state.workspaces.allSpaces.map(\.id)
                .contains(SpaceID("2"))
        )
        try core.persistProfile(named: "Desk", modes: nil)
        let saved = try core.profiles.read(name: "Desk")
        #expect(!saved.declaredSpaces.contains(SpaceID("2")))
        #expect(saved.spaceMonitorMap.view(count: 2).isEmpty)
    }

    @Test("a listed Space keeps its other counts' pins")
    func listedSpaceKeepsPins() throws {
        var profile = desk()
        profile.unpinUnlisted()
        #expect(profile.spaceMonitorMap == desk().spaceMonitorMap)
        profile.spaces = [SpaceID("1")]
        profile.unpinUnlisted()
        #expect(profile.spaceMonitorMap.isEmpty)
    }
}
