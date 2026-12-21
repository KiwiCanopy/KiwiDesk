import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Splitting a screen or making it whole rearranges the Spaces on
/// it, so a listener hears one `space_change`; the same split again,
/// or a refused one, sends none (#4116).
@Suite("Space arrangement events (#4116)", .serialized)
@MainActor
struct SpaceArrangementEventTests {
    private let wide = Display(
        id: DisplayID(904_116),
        name: "Wide",
        frame: CGRect(x: 0, y: 0, width: 3440, height: 1440)
    )
    private let split: [JSONValue] = [
        .number(1), .string("side_by_side"), .number(1720), .number(1720),
    ]

    private func core() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-4116-\(UUID().uuidString)")
        )
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        core.state.workspaces.upsertDisplay(wide)
        return core
    }

    /// Counts `space_change` from now on.
    private func counting(_ core: KiwiCore) -> () -> Int {
        var count = 0
        core.bus.addSink { event, _ in
            if event == .spaceChange { count += 1 }
        }
        return { count }
    }

    private func areas(_ core: KiwiCore) -> Int {
        core.state.workspaces.placements(of: wide.id).count
    }

    @Test("a split sends one space_change")
    func splitSendsOne() throws {
        let core = try core()
        let count = counting(core)
        #expect(core.execute("set_display_areas", args: split).isSuccess)
        try #require(areas(core) == 2)
        #expect(count() == 1)
    }

    @Test("making the screen whole sends one")
    func wholeSendsOne() throws {
        let core = try core()
        _ = core.execute("set_display_areas", args: split)
        try #require(areas(core) == 2)
        let count = counting(core)
        let whole = core.execute("set_display_areas", args: [.number(1)])
        #expect(whole.isSuccess)
        try #require(areas(core) == 1)
        #expect(count() == 1)
    }

    @Test("merging the focused area sends one")
    func mergingFocusedArea() throws {
        let core = try core()
        _ = core.execute("set_display_areas", args: split)
        let right = try #require(
            core.state.workspaces.placements(of: wide.id).last
        )
        let space = SpaceID("9")
        core.state.workspaces.ensureSpace(space)
        core.state.workspaces.assign(space, to: right.id)
        core.state.workspaces.activate(space)
        let count = counting(core)
        _ = core.execute("set_display_areas", args: [.number(1)])
        try #require(areas(core) == 1)
        #expect(count() == 1)
    }

    @Test("the same split again sends none")
    func sameSplitSendsNone() throws {
        let core = try core()
        _ = core.execute("set_display_areas", args: split)
        let count = counting(core)
        #expect(core.execute("set_display_areas", args: split).isSuccess)
        #expect(count() == 0)
    }

    @Test("a refused split sends none")
    func refusedSendsNone() throws {
        let core = try core()
        let count = counting(core)
        let short: [JSONValue] = [
            .number(1), .string("side_by_side"), .number(1000), .number(1000),
        ]
        #expect(!core.execute("set_display_areas", args: short).isSuccess)
        #expect(count() == 0)
    }

    private func load(_ core: KiwiCore, _ lua: String) throws {
        try (lua + "\n").write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )
        core.loadConfig()
    }

    private let luaSplit =
        #"KiwiDesk.set_display_areas(1, "side_by_side", 1720, 1720)"#

    /// Counts `space_change` from now on, and whether each came
    /// while the config was still loading.
    private func countingLoads(_ core: KiwiCore) -> () -> [Bool] {
        var sent: [Bool] = []
        core.bus.addSink { event, _ in
            if event == .spaceChange { sent.append(core.configLoading) }
        }
        return { sent }
    }

    @Test("a reload that changes the split sends one, after the load")
    func reloadChangeSendsOne() throws {
        let core = try core()
        // A Lua-owned config, so no Starter profile is seeded.
        try load(core, "KiwiDesk.set_display_areas(1)")
        try #require(core.profiles.active == nil)
        let sent = countingLoads(core)
        try load(core, luaSplit)
        try #require(areas(core) == 2)
        #expect(sent() == [false])
    }

    @Test("a reload that drops its split sends one")
    func reloadDropSendsOne() throws {
        let core = try core()
        try load(core, luaSplit)
        try #require(core.profiles.active == nil)
        try #require(areas(core) == 2)
        let sent = countingLoads(core)
        // No `set_display_areas` this time: the load's tail makes the
        // screen whole, a change no command sees.
        try load(core, #"KiwiDesk.set_mode("1", "stack")"#)
        try #require(areas(core) == 1)
        #expect(sent() == [false])
    }

    @Test("a reload that only reorders the Spaces sends one")
    func reloadReorderSendsOne() throws {
        let core = try core()
        let first = #"""
            KiwiDesk.set_display_areas(1)
            KiwiDesk.set_mode("A", "stack")
            KiwiDesk.set_mode("B", "stack")
            """#
        try load(core, first)
        try #require(core.profiles.active == nil)
        let order = core.state.workspaces.allSpaces.map(\.id.raw)
        let sent = countingLoads(core)
        let swapped = #"""
            KiwiDesk.set_display_areas(1)
            KiwiDesk.set_mode("B", "stack")
            KiwiDesk.set_mode("A", "stack")
            """#
        try load(core, swapped)
        let after = core.state.workspaces.allSpaces.map(\.id.raw)
        try #require(after != order)
        #expect(sent() == [false])
    }

    @Test("an unchanged reload sends none")
    func unchangedReloadSendsNone() throws {
        let core = try core()
        try load(core, luaSplit)
        try #require(core.profiles.active == nil)
        let count = counting(core)
        try load(core, luaSplit)
        try #require(areas(core) == 2)
        #expect(count() == 0)
    }
}
