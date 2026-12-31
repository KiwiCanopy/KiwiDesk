import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A cold boot runs `init.lua` before any screen is published, so a
/// split or a bar's per-screen value given by screen name or number
/// waits for the first report of a screen, in call order with the
/// held pins (#3640, beside #3631's `BootSpacePinTests`).
@Suite("Boot applies init.lua's screen splits (#3640)", .serialized)
@MainActor
struct BootDisplayAreaTests {
    private static let external = Display(
        id: DisplayID(900_641),
        name: "LG HDR 4K",
        frame: CGRect(x: 0, y: 0, width: 2560, height: 1440)
    )
    private static let builtIn = Display(
        id: DisplayID(900_640),
        name: "Built-in Retina Display",
        frame: CGRect(x: 2560, y: 0, width: 1512, height: 982)
    )
    private static let split = """
        KiwiDesk.set_display_areas(
          "Built-in Retina Display", "side_by_side", 756, 756)
        """
    private static var rightArea: String {
        "\(builtIn.fingerprint)#1"
    }

    private func makeCore() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3640-\(UUID().uuidString)")
        )
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        return core
    }

    private func load(_ core: KiwiCore, _ lua: String) throws {
        try (lua + "\n").write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )
        core.loadConfig()
    }

    private func areas(_ core: KiwiCore) -> Int {
        core.state.workspaces.placements(of: Self.builtIn.id).count
    }

    private func dock(_ core: KiwiCore) {
        core.handle(.displaysChanged([Self.external, Self.builtIn]))
    }

    /// Runs `body` with the external screen as main, so screen 2 is
    /// the built-in one. It hands over the builder, since a build
    /// installs the machine's own main.
    private func externalMain(
        _ body: (_ build: () throws -> KiwiCore) throws -> Void
    ) throws {
        let saved = PositionalDisplays.mainIDOverride
        defer { PositionalDisplays.mainIDOverride = saved }
        try body {
            let core = try makeCore()
            PositionalDisplays.mainIDOverride = { Self.external.id }
            return core
        }
    }

    @Test("a split by name loaded with no screen lands at the report")
    func nameSplitApplies() throws {
        let core = try makeCore()
        try load(core, Self.split)
        #expect(core.tiler.settings.displayAreas.isEmpty)
        dock(core)
        #expect(areas(core) == 2)
        #expect(core.heldScreenCalls.isEmpty)
        // The held split is Lua's: a reload that drops it undoes it.
        // The reload keeps a setting so `init.lua` still owns them.
        try load(core, #"space_bar.set_visibility("auto")"#)
        #expect(areas(core) == 1)
    }

    /// A stored number names its count (#3644), and none is known
    /// before the report, so a number waits too and is stored at
    /// the count the report connects — Screen 1 of two, never of one.
    @Test("a split by number waits for the report's count")
    func numberSplitApplies() throws {
        try externalMain { build in
            let core = try build()
            try load(
                core,
                #"KiwiDesk.set_display_areas(2, "side_by_side", 756, 756)"#
            )
            #expect(core.tiler.settings.displayAreas.isEmpty)
            dock(core)
            #expect(core.heldScreenCalls.isEmpty)
            #expect(
                core.tiler.settings.displayAreas["2/2"]?.areas
                    .map(\.w) == [500, 500]
            )
            #expect(areas(core) == 2)
            let screenOne = try build()
            try load(
                screenOne,
                #"KiwiDesk.set_display_areas(1, "side_by_side", 1280, 1280)"#
            )
            dock(screenOne)
            #expect(screenOne.tiler.settings.displayAreas["1/1"] == nil)
            #expect(screenOne.tiler.settings.displayAreas["2/1"] != nil)
        }
    }

    /// A fingerprint needs the order at the report to give it a
    /// number, so it waits now too (#3647 ▸ lane 3).
    @Test("a split by fingerprint waits for the report")
    func fingerprintSplitWaits() throws {
        let core = try makeCore()
        try load(
            core,
            """
            KiwiDesk.set_display_areas(
              "\(Self.builtIn.fingerprint)", "side_by_side", 756, 756)
            """
        )
        #expect(core.tiler.settings.displayAreas.isEmpty)
        #expect(!core.heldScreenCalls.isEmpty)
        dock(core)
        #expect(areas(core) == 2)
    }

    @Test("a pin on an area of a held split lands in that area")
    func pinFollowsItsHeldSplit() throws {
        let core = try makeCore()
        let pin = """
            KiwiDesk.pin_space_to_display("Calls", "\(Self.rightArea)")
            """
        try load(core, Self.split + "\n" + pin)
        dock(core)
        #expect(core.spacePins["Calls"] == Self.rightArea)
    }

    @Test("an area named behind a held split keeps its name")
    func nameFollowsItsHeldSplit() throws {
        let core = try makeCore()
        let lua = """
            KiwiDesk.set_display_area_name("\(Self.rightArea)", "Right")
            KiwiDesk.pin_space_to_display("Calls", "Right")
            """
        try load(core, Self.split + "\n" + lua)
        dock(core)
        let split = core.tiler.settings.displayAreas
            .split(
                on: Self.builtIn.fingerprint,
                order: core.liveScreenOrder,
                floors: .unfloored
            )
        #expect(split?.areas.first { $0.id == 1 }?.name == "Right")
        #expect(core.spacePins["Calls"] == Self.rightArea)
    }

    @Test("a call outside a config load answers as it always did")
    func callOutsideALoadIsNotHeld() throws {
        let core = try makeCore()
        let reply = core.execute(
            "set_display_areas",
            args: [
                .string(Self.builtIn.name), .string("side_by_side"),
                .number(756), .number(756),
            ]
        )
        #expect(!reply.isSuccess)
        #expect(core.heldScreenCalls.isEmpty)
    }

    @Test("a bar value by name writes every area of a held split")
    func barCallFansOutOverTheSplit() throws {
        let core = try makeCore()
        let bar = """
            space_bar.set_visibility("hidden", "Built-in Retina Display")
            """
        try load(core, Self.split + "\n" + bar)
        #expect(
            core.tiler.settings.spaceBarStyle.visibilityOverride.isEmpty
        )
        dock(core)
        let screen = try #require(core.screenSlot(of: Self.builtIn.id))
        #expect(
            Set(core.tiler.settings.spaceBarStyle.visibilityOverride.keys)
                == [screen, "\(screen)#1"]
        )
    }

    /// A number waits for the report's count (#3644), and the
    /// screen holding it there draws it.
    @Test("a bar edge by number lands on that screen at the report")
    func edgeByNumberApplies() throws {
        try externalMain { build in
            let core = try build()
            try load(core, #"space_bar.set_edge("left", 1)"#)
            #expect(core.tiler.settings.spaceBarStyle.edgeOverride.isEmpty)
            dock(core)
            #expect(
                core.tiler.settings.spaceBarStyle.edgeOverride
                    == ["2/1": .left]
            )
            let first = try #require(
                core.state.workspaces.allDisplays.first {
                    core.screenSlot(of: $0.id) == "2/1"
                }
            )
            #expect(core.settings(on: first.id).spaceBarStyle.edge == .left)
            // An area's `N#id` waits too, and lands at that count.
            let area = try build()
            try load(
                area,
                #"KiwiDesk.set_display_areas(1, "side_by_side", 1280, 1280)"#
                    + "\n" + #"space_bar.set_edge("right", "1#1")"#
            )
            #expect(area.tiler.settings.spaceBarStyle.edgeOverride.isEmpty)
            dock(area)
            #expect(
                area.tiler.settings.spaceBarStyle.edgeOverride["2/1#1"]
                    == .right
            )
        }
    }

    @Test("a report of no screen keeps what is held")
    func emptyReportKeepsTheList() throws {
        let core = try makeCore()
        try load(core, Self.split)
        core.handle(.displaysChanged([]))
        let held = core.heldScreenCalls.filter(\.isSplit)
        #expect(!held.isEmpty)
        dock(core)
        #expect(areas(core) == 2)
    }

    @Test("a load whose settings a profile replaced holds nothing")
    func replacedLoadDropsItsHeldCalls() throws {
        let core = try makeCore()
        let profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false
        )
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, Self.split)
        let held = core.heldScreenCalls.filter(\.isSettings)
        #expect(held.isEmpty)
        dock(core)
        #expect(areas(core) == 1)
    }

    /// A load that holds a split settles once that split is stored:
    /// settled first, the screen Lua split before would go whole,
    /// and its merge would move the right area's value to the left.
    @Test("a held split defers the load's settle")
    func heldSplitDefersTheSettle() throws {
        let core = try makeCore()
        dock(core)
        let byPrint = """
            KiwiDesk.set_display_areas(
              "\(Self.builtIn.fingerprint)", "side_by_side", 756, 756)
            """
        try load(core, byPrint)
        try #require(areas(core) == 2)
        core.handle(.displaysChanged([]))
        let bar = """
            space_bar.set_visibility("hidden", "\(Self.rightArea)")
            """
        try load(core, Self.split + "\n" + bar)
        dock(core)
        #expect(areas(core) == 2)
        let right = try #require(
            core.liveScreenOrder.slot(
                of: ScreenAreaKey(parsing: Self.rightArea)
            )
        )
        #expect(
            core.tiler.settings.spaceBarStyle.visibilityOverride
                == [right.description: .hidden]
        )
    }
}
