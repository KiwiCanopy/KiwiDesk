import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Keep on the Starter writes its file and the Starter stays the
/// Starter (#3644 ▸ ruling 2026-12-01, shape A): Keep is a
/// one-click live change, never a user save. The control is the
/// same keep onto a profile of the user's own.
@Suite("Starter keep (#3644)", .serialized)
@MainActor
struct StarterKeepTests {
    /// A core with `Desk` live, flagged the Starter where asked.
    private func core(starter: Bool) throws -> KiwiCore {
        let core = try KeepFixture.core()
        var profile = KeepFixture.profile("Desk")
        profile.isStarterSetup = starter
        try core.profiles.save(profile)
        KeepFixture.load("Desk", core)
        return core
    }

    private func modeKeep(_ core: KiwiCore) -> TouchedLeaf? {
        let mode = KeepFixture.report(
            core,
            "set_mode",
            [.string("1"), .string("monocle")]
        )
        let ids = (mode.changes?.touched ?? []).map(\.id)
        let outcome = core.keep(paths: ids.compactMap(KeepPointer.path))
        return outcome.refused.first ?? outcome.kept.first
    }

    @Test(
        "a keep onto the Starter writes its file and keeps the stamp",
        arguments: [true, false]
    )
    func keepWrites(starter: Bool) throws {
        let core = try core(starter: starter)
        let leaf = try #require(modeKeep(core))
        #expect(leaf.notKeepable == nil)
        let stored = try core.profiles.read(name: "Desk")
        #expect(stored.spaceModes["1"] == .monocle)
        #expect(stored.isStarterSetup == starter)
    }

    @Test("the change report names no reason on the Starter")
    func reportIsKeepable() throws {
        let core = try core(starter: true)
        let mode = KeepFixture.report(
            core,
            "set_mode",
            [.string("1"), .string("monocle")]
        )
        let leaf = try #require(KeepFixture.leaf(mode, "/space_modes"))
        #expect(leaf.notKeepable == nil)
    }

    /// A live change on the Starter is listed, and Keep clears it.
    @Test("a kept live setting on the Starter leaves no unsaved row")
    func liveKeepClears() throws {
        let core = try core(starter: true)
        _ = core.execute("border.set_width", args: [.number(9)])
        let unsaved = try #require(core.unsavedLiveSettings())
        #expect(!unsaved.leaves.isEmpty)
        let path = try #require(KeepPointer.path("/settings/border/width"))
        let outcome = core.keep(paths: [path])
        #expect(outcome.refused.isEmpty)
        let stored = try core.profiles.read(name: "Desk")
        #expect(stored.settings.borderStyle.width == 9)
        #expect(stored.isStarterSetup)
        // Nil is "nothing unsaved".
        #expect(core.unsavedLiveSettings()?.leaves.isEmpty ?? true)
    }
}

/// The Layout menu's and KiwiHub's Keep on the seeded Starter
/// (`keepLayouts`), offered and written like any profile's.
@Suite("Starter layout keep (#3644)", .serialized)
@MainActor
struct StarterLayoutKeepTests {
    private let builtIn = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )

    @Test("Keep in Profile on the Starter is offered and writes")
    func keepLayoutsWrites() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-3644-keep-\(UUID().uuidString)"
                )
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([builtIn]))
        core.seedFirstRunStarterProfile()
        let starter = try #require(core.profiles.currentName)
        let space = try #require(core.state.workspaces.allSpaces.first)
        let before = try core.profiles.read(name: starter)
        #expect(before.isStarterSetup)
        let mode: LayoutMode =
            before.spaceModes[space.id] == .grid ? .bsp : .grid
        core.execute(
            "set_mode",
            args: [.string(space.id.raw), .string(mode.rawValue)]
        )
        let picker = try #require(core.layoutPickerState(for: space.id))
        #expect(picker.profile == starter)
        #expect(picker.keepArmed)
        let keepTitle = L(
            "menu.layout.keep",
            "Keep in Profile “%1$@”",
            starter
        )
        let rows = core.layoutModeMenuRows(for: space.id)
        #expect(rows.contains { $0.title == keepTitle && $0.enabled })
        try core.keepLayouts()
        let stored = try core.profiles.read(name: starter)
        #expect(stored.spaceModes[space.id] == mode)
        #expect(stored.isStarterSetup)
        #expect(core.profiles.activeIsStarterSetup)
    }
}
