import Testing

@testable import KiwiDeskCore

/// `reset_space_overrides` (#4362): the Space follows the shared
/// layout values again, for the session until a keep stores it.
@Suite("Resetting a Space's own values (#4362)", .serialized)
@MainActor
struct ResetSpaceOverridesTests {
    /// Space 1 with its own Stack, Grid and gap values.
    private func seeded() throws -> KiwiCore {
        let core = try KeepFixture.core()
        var stack = StackOverride()
        stack.masterRatio = 0.7
        core.tiler.settings.stack.override["1"] = stack
        var grid = GridOverride()
        grid.columns = 5
        core.tiler.settings.grid.override["1"] = grid
        core.tiler.settings.minWindowSizeOverride["1"] = 280
        return core
    }

    private func reset(_ core: KiwiCore, _ args: String...) -> Bool {
        core.execute("reset_space_overrides", args: args.map { .string($0) })
            .isSuccess
    }

    @Test("without a layout every layout's values go, the rest stay")
    func all() throws {
        let core = try seeded()
        #expect(reset(core, "1"))
        #expect(core.tiler.settings.stack.override["1"] == nil)
        #expect(core.tiler.settings.grid.override["1"] == nil)
        #expect(core.tiler.settings.minWindowSizeOverride["1"] != nil)
    }

    @Test("a named layout's values go alone")
    func one() throws {
        let core = try seeded()
        #expect(reset(core, "1", "stack"))
        #expect(core.tiler.settings.stack.override["1"] == nil)
        #expect(core.tiler.settings.grid.override["1"] != nil)
    }

    @Test("a dragged size goes with the value it hid")
    func dragged() throws {
        let core = try seeded()
        core.writeMasterRatio(0.6, for: "1")
        try #require(core.sessionRatios(of: "1").masterRatio == 0.6)
        #expect(reset(core, "1", "stack"))
        #expect(core.sessionRatios(of: "1").masterRatio == nil)
    }

    @Test("a dragged size stays where the Space had none of its own")
    func draggedOverShared() throws {
        let core = try KeepFixture.core()
        var stack = StackOverride()
        stack.masterOrientation = .horizontal
        core.tiler.settings.stack.override["1"] = stack
        core.writeMasterRatio(0.6, for: "1")
        try #require(core.sessionRatios(of: "1").masterRatio == 0.6)
        #expect(reset(core, "1", "stack"))
        #expect(core.tiler.settings.stack.override["1"] == nil)
        #expect(core.sessionRatios(of: "1").masterRatio == 0.6)
    }

    /// The shared count of two leaves window 3 alone on its side
    /// (#4236).
    @Test("a size the shared master count empties goes")
    func masterCount() throws {
        let core = try KeepFixture.core()
        core.desktopMemory.readWindowSpace = { _ in .gone }
        for id: UInt32 in 1...3 {
            core.state.windows.upsert(
                ManagedWindow(id: WindowID(id), pid: 7, appName: "App")
            )
            core.state.workspaces.add(WindowID(id), to: "1")
        }
        core.setSpaceMode("1", .stack, keepingSizes: false)
        core.tiler.settings.stack.masterCount = 2
        var stack = StackOverride()
        stack.masterCount = 1
        core.tiler.settings.stack.override["1"] = stack
        let last = WindowID(3)
        core.state.workspaces.withSpace("1") { $0.stackWeights[last] = 2 }
        try #require(core.state.workspaces["1"]?.stackWeights[last] == 2)
        #expect(reset(core, "1", "stack"))
        #expect(core.state.workspaces["1"]?.stackWeights[last] == nil)
    }

    @Test("the reset is unsaved until a keep")
    func unsaved() throws {
        let core = try seeded()
        try core.persistProfile(named: "Work", modes: nil)
        let read = {
            try core.profiles.read(name: "Work").settings.stack.override["1"]
        }
        try #require(try read() != nil)
        #expect(reset(core, "1", "stack"))
        #expect(try read() != nil)
        try core.persistProfile(named: "Work", modes: nil)
        #expect(try read() == nil)
    }

    @Test("an unknown Space, a floating or an unknown layout is refused")
    func refusals() throws {
        let core = try seeded()
        let before = core.tiler.settings
        #expect(!reset(core))
        #expect(!reset(core, "nope"))
        #expect(!reset(core, "1", "floating"))
        #expect(!reset(core, "1", "nope"))
        #expect(core.tiler.settings == before)
    }
}
