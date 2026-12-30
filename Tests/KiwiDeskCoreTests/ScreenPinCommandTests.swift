import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `unpin_space` and `renumber_screen` (#4360): session overrides a
/// `save_profile` stores.
@Suite("Unpin and renumber verbs (#4360)", .serialized)
@MainActor
struct ScreenPinCommandTests {
    private let left = Display(
        id: DisplayID(1),
        name: "A",
        frame: CGRect(x: 0, y: 0, width: 400, height: 400)
    )
    private let right = Display(
        id: DisplayID(2),
        name: "B",
        frame: CGRect(x: 400, y: 0, width: 400, height: 400)
    )

    /// "Work" is live on `screens`, A–B unless named, Space 2 pinned
    /// to Screen 2.
    private func loaded(on screens: [Display]? = nil) throws -> KiwiCore {
        let screens = screens ?? [left, right]
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-4360p-\(UUID().uuidString)")
        )
        core.handle(.displaysChanged(screens))
        try core.profiles.write(
            Profile(
                name: "Work",
                monitorSets: [
                    MonitorSet(monitors: screens.map(\.fingerprint))
                ],
                spaceMonitorMap: ScreenPins([
                    "2": ScreenSlotKey(count: 2, number: 2)!
                ]),
                spaces: ["1", "2", "3"],
                spaceModes: ["1": .bsp, "2": .bsp, "3": .bsp],
                settings: TilingSettings()
            )
        )
        try core.loadProfile(named: "Work")
        #expect(core.spacePins["2"] == screens[1].fingerprint)
        return core
    }

    private func stored(_ core: KiwiCore) throws -> [SpaceID: ScreenSlotKey] {
        try core.profiles.read(name: "Work").spaceMonitorMap.view(count: 2)
    }

    @Test("an unpinned Space follows main, and a save stores it")
    func unpin() throws {
        let core = try loaded()
        #expect(
            core.execute("unpin_space", args: [.string("2")]) == .ok()
        )
        #expect(core.spacePins["2"] == nil)
        #expect(try stored(core)["2"] != nil)
        core.execute("save_profile", args: [.string("Work")])
        #expect(try stored(core)["2"] == nil)
    }

    @Test("a pin to a missing screen goes too")
    func unpinMissing() throws {
        let core = try loaded()
        core.spacePins["3"] = "Gone:1x1"
        #expect(
            core.execute("unpin_space", args: [.string("3")]) == .ok()
        )
        #expect(core.spacePins["3"] == nil)
        #expect(core.spacePins["2"] == "B:400x400")
    }

    /// `init.lua` runs before any screen is known (#3631).
    @Test("a pin held for the first screen report goes too")
    func unpinHeld() {
        let core = makeTestCore()
        let two = JSONValue.string("2")
        core.execute("pin_space_to_display", args: [two, .string("B")])
        #expect(core.execute("unpin_space", args: [two]) == .ok())
        core.handle(.displaysChanged([left, right]))
        #expect(core.spacePins["2"] != "B:400x400")
    }

    @Test("an unpinned Space is no error; an unknown one is")
    func unpinRefusals() throws {
        let core = try loaded()
        let run = { core.execute("unpin_space", args: $0) }
        #expect(run([.string("1")]) == .ok())
        #expect(!run([.string("nope")]).isSuccess)
        #expect(!run([]).isSuccess)
    }

    @Test("a renumber swaps two screens, and pins follow the number")
    func renumber() throws {
        let core = try loaded()
        core.spacePins["3"] = "Gone:1x1"
        var told: [ProfilesChange] = []
        core.settingsLink.onProfilesChanged = { told.append($0) }
        let args: [JSONValue] = [.string("B"), .number(1)]
        #expect(core.execute("renumber_screen", args: args) == .ok())
        #expect(told == [.listed])
        #expect(core.screenNumber(of: right.id) == 1)
        #expect(core.screenNumber(of: left.id) == 2)
        #expect(core.spacePins["2"] == "A:400x400")
        #expect(core.state.workspaces.display(of: "2") == left.id)
        // No number stores this one, so it stays as it was.
        #expect(core.spacePins["3"] == "Gone:1x1")
        core.execute("save_profile", args: [.string("Work")])
        let work = try core.profiles.read(name: "Work")
        #expect(
            work.monitorSets.map(\.monitors) == [["B:400x400", "A:400x400"]]
        )
        #expect(try stored(core)["2"]?.number == 2)
    }

    /// Space 3 has no pin, so nothing asks for it on either screen.
    @Test("a renumber leaves a Space moved by hand where it is")
    func renumberKeepsAHandMove() throws {
        let core = try loaded()
        let main = try #require(core.state.workspaces.display(of: "3"))
        let other = main == left.id ? right : left
        let args: [JSONValue] = [.string("3"), .string(other.name)]
        core.execute("move_space_to_display", args: args)
        try #require(core.state.workspaces.display(of: "3") == other.id)
        let swap: [JSONValue] = [.string("B"), .number(1)]
        #expect(core.execute("renumber_screen", args: swap) == .ok())
        #expect(core.state.workspaces.display(of: "3") == other.id)
        #expect(core.state.workspaces.display(of: "2") == left.id)
    }

    /// Screen 1 is split; temporary Space 9 is pinned to its second
    /// area. A renumber takes the split away and the next brings it
    /// back, the pin the same key throughout.
    @Test(
        "a pinned area that comes back takes its Space, unless moved",
        arguments: [false, true]
    )
    func renumberBringsAnAreaBack(_ isMoved: Bool) throws {
        let a = wide(11, "A", x: 0)
        let b = wide(12, "B", x: 3000)
        let core = try loaded(on: [a, b])
        try #require(core.screenNumber(of: a.id) == 1)
        core.tiler.settings.displayAreas["2/1"] = halves
        addNine(core, pinnedTo: "\(a.fingerprint)#1")
        let area = PlacementID(display: a.id, area: 1)
        try #require(core.isTemporary(nine))
        try #require(core.state.workspaces.placement(of: nine) == area)
        if isMoved {
            core.execute(
                "move_space_to_display",
                args: [.string("9"), .string("B")]
            )
        }
        let run = { (number: Double) in
            core.execute(
                "renumber_screen",
                args: [.string("A"), .number(number)]
            )
        }
        #expect(run(2) == .ok())
        try #require(core.state.workspaces.placements(of: a.id).count == 1)
        #expect(run(1) == .ok())
        try #require(core.state.workspaces.placements(of: a.id).count == 2)
        if isMoved {
            #expect(core.state.workspaces.display(of: nine) == b.id)
        } else {
            #expect(core.state.workspaces.spaces(on: area) == [nine])
        }
    }

    /// A keeps its second area under both numbers and gains a third,
    /// which Space 9 is pinned to; a hand put it in the second.
    @Test("a renumber leaves a Space in the area a hand put it")
    func renumberKeepsAHandMovedArea() throws {
        let a = wide(11, "A", x: 0)
        let core = try loaded(on: [a, wide(12, "B", x: 3000)])
        core.tiler.settings.displayAreas["2/1"] = halves
        core.tiler.settings.displayAreas["2/2"] = ScreenShares(
            areas: [
                ScreenArea(id: 0, x: 0, y: 0, w: 300, h: 1000),
                ScreenArea(id: 1, x: 300, y: 0, w: 300, h: 1000),
                ScreenArea(id: 2, x: 600, y: 0, w: 400, h: 1000),
            ]
        )
        addNine(core, pinnedTo: "\(a.fingerprint)#2")
        let second = PlacementID(display: a.id, area: 1)
        core.state.workspaces.assign(nine, to: second)
        try #require(core.state.workspaces.placement(of: nine) == second)
        let args: [JSONValue] = [.string("A"), .number(2)]
        #expect(core.execute("renumber_screen", args: args) == .ok())
        try #require(core.state.workspaces.placements(of: a.id).count == 3)
        #expect(core.state.workspaces.placement(of: nine) == second)
    }

    private let nine = SpaceID("9")

    /// Temporary Space 9, a window in it, laid out by its pin.
    private func addNine(_ core: KiwiCore, pinnedTo pin: String) {
        let window = ManagedWindow(id: WindowID(90), pid: 1, appName: "App")
        core.state.workspaces.ensureSpace(nine)
        core.state.windows.upsert(window)
        core.state.workspaces.add(window.id, to: nine)
        core.spacePins[nine] = pin
        core.resolveSpaceDisplays(of: [nine])
    }

    private func wide(_ id: UInt32, _ name: String, x: CGFloat) -> Display {
        Display(
            id: DisplayID(id),
            name: name,
            frame: CGRect(x: x, y: 0, width: 3000, height: 1000)
        )
    }

    private let halves = ScreenShares(
        areas: [
            ScreenArea(id: 0, x: 0, y: 0, w: 500, h: 1000),
            ScreenArea(id: 1, x: 500, y: 0, w: 500, h: 1000),
        ]
    )

    /// Screen 2 is split in halves, which only the wide screen fits
    /// at `floor`; Settings greys the same number.
    @Test(
        "a number too small a screen is refused, unless no order fits",
        arguments: [(800.0, false), (2000.0, true)]
    )
    func renumberFits(_ floor: Double, _ isTaken: Bool) {
        let core = makeTestCore()
        let wide = Display(
            id: DisplayID(3),
            name: "Wide",
            frame: CGRect(x: 400, y: 0, width: 3000, height: 1000)
        )
        core.handle(.displaysChanged([left, wide]))
        core.tiler.settings.minWindowSizes = MinWindowSizes(
            all: .square(floor)
        )
        core.tiler.settings.displayAreas["2/2"] = halves
        #expect(core.screenNumber(of: wide.id) == 2)
        let reply = core.execute(
            "renumber_screen",
            args: [.string("Wide"), .number(1)]
        )
        #expect(reply.isSuccess == isTaken)
        #expect(core.screenNumber(of: wide.id) == (isTaken ? 1 : 2))
    }

    @Test("a number no connected screen holds is refused")
    func renumberRefusals() throws {
        let core = try loaded()
        let run = { core.execute("renumber_screen", args: $0) }
        #expect(!run([.string("B"), .number(3)]).isSuccess)
        #expect(!run([.string("B"), .number(0)]).isSuccess)
        #expect(!run([.string("B")]).isSuccess)
        #expect(!run([.string("Z"), .number(1)]).isSuccess)
        #expect(core.screenNumber(of: right.id) == 2)
    }
}
