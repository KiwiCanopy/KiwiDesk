import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Forgetting a count's last setup forgets its arrangement (#3644 ▸
/// data-model ruling 7): the pins, the splits and the bars' values
/// of that count go, and the profile stops knowing it — save a
/// profile's only count, which stays dormant with its pins, and a
/// claim, which keeps the count dormant (#1530).
@Suite("Forgetting a count's arrangement (#3644)", .serialized)
@MainActor
struct ForgetArrangementTests {
    private let laptop = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )
    private let lg = "LG:2560x1440"
    private let a = SpaceID("A")

    private func key(_ raw: String) -> ScreenSlotKey {
        ScreenSlotKey(parsing: raw)!
    }

    /// "Desk" knows two screens (LG + laptop) and, unless `oneOnly`,
    /// one (the laptop alone), with a pin, a split and a bar edge
    /// at each; the laptop alone is connected.
    private func desk(oneOnly: Bool = false) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-fgt-\(UUID().uuidString)")
        )
        core.handle(.displaysChanged([laptop]))
        let halves = ScreenShares(
            areas: [
                ScreenArea(id: 0, x: 0, y: 0, w: 500, h: 1000),
                ScreenArea(id: 1, x: 500, y: 0, w: 500, h: 1000),
            ]
        )
        var settings = TilingSettings()
        settings.displayAreas = ["2/1": halves, "1/1": halves]
        settings.spaceBarStyle.edgeOverride = ["2/1": .top, "1/1": .left]
        var sets = [MonitorSet(monitors: [lg, laptop.fingerprint])]
        if !oneOnly {
            sets.append(MonitorSet(monitors: [laptop.fingerprint]))
        }
        var profile = Profile(
            name: "Desk",
            monitorSets: sets,
            spaces: [a],
            spaceModes: [:],
            settings: settings
        )
        profile.replacePins(
            with: ScreenPins([a: key("2/1")])
        )
        if !oneOnly { profile.pin(a, to: key("1/1")) }
        try core.profiles.write(profile)
        return core
    }

    @Test("the last setup of a count takes the count's arrangement")
    func lastSetupTakesTheArrangement() throws {
        let core = try desk()
        try core.forgetMonitorSet([lg, laptop.fingerprint])
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [1])
        #expect(desk.spaceMonitorMap.view(count: 2).isEmpty)
        #expect(desk.spaceMonitorMap.view(count: 1)[a] == key("1/1"))
        #expect(desk.settings.displayAreas.keys.sorted() == ["1/1"])
        #expect(desk.settings.spaceBarStyle.edgeOverride == ["1/1": .left])
    }

    @Test("a forget from the live profile survives its next Save")
    func liveForgetSurvivesSave() throws {
        let core = try desk()
        try core.loadProfile(named: "Desk")
        #expect(core.tiler.settings.displayAreas["2/1"] != nil)
        try core.forgetMonitorSet([lg, laptop.fingerprint])
        #expect(core.tiler.settings.displayAreas["2/1"] == nil)
        try core.persistProfile(named: "Desk", modes: nil)
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [1])
        #expect(desk.settings.displayAreas["2/1"] == nil)
        #expect(desk.settings.spaceBarStyle.edgeOverride["2/1"] == nil)
        #expect(desk.settings.displayAreas["1/1"] != nil)
    }

    @Test("a profile's only count stays dormant with its arrangement")
    func onlyCountStaysDormant() throws {
        let core = try desk(oneOnly: true)
        try core.forgetMonitorSet([lg, laptop.fingerprint])
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.isDormant)
        #expect(desk.screenCounts == [2])
        #expect(desk.spaceMonitorMap.view(count: 2)[a] == key("2/1"))
        #expect(desk.settings.displayAreas["2/1"] != nil)
    }

    @Test("another setup of the count keeps the arrangement")
    func anotherSetupKeepsIt() throws {
        let core = try desk()
        var desk = try core.profiles.read(name: "Desk")
        desk.upsert(
            MonitorSet(monitors: ["DELL:1920x1080", laptop.fingerprint])
        )
        try core.profiles.write(desk)
        try core.forgetMonitorSet([lg, laptop.fingerprint])
        desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [1, 2])
        #expect(desk.spaceMonitorMap.view(count: 2)[a] == key("2/1"))
        #expect(desk.settings.displayAreas["2/1"] != nil)
    }

    @Test("a claim keeps the count dormant with its pins")
    func claimKeepsTheCount() throws {
        let core = try desk()
        try core.profiles.write(
            Profile(
                name: "Other",
                monitorSets: [MonitorSet(monitors: [laptop.fingerprint])],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        try core.profiles.claim([lg, laptop.fingerprint], for: "Other")
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [1, 2])
        #expect(desk.spaceMonitorMap.view(count: 2)[a] == key("2/1"))
    }
}
