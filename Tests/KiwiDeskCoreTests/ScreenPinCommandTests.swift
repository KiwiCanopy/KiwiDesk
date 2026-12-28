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

    /// "Work" is live on A–B, Space 2 pinned to Screen 2.
    private func loaded() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-4360p-\(UUID().uuidString)")
        )
        core.handle(.displaysChanged([left, right]))
        try core.profiles.write(
            Profile(
                name: "Work",
                monitorSets: [
                    MonitorSet(monitors: ["A:400x400", "B:400x400"])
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
        #expect(core.spacePins["2"] == "B:400x400")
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
        let args: [JSONValue] = [.string("B"), .number(1)]
        #expect(core.execute("renumber_screen", args: args) == .ok())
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
