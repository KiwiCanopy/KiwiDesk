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
