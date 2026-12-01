import Foundation
import Testing

@testable import KiwiDeskCore

/// `keep_settings` and Settings' live Keep never write the Starter
/// (#3644 ▸ newcomers ruling 5): a profile-owned leaf is judged
/// `built_in_starter`, and the file stays as it was. The control is
/// `KeepSettingsTests` ▸ `ownProfileKeeps`, the same keep onto a
/// profile of the user's own.
@Suite("Starter keep refusal (#3644)", .serialized)
@MainActor
struct StarterKeepRefusalTests {
    /// A core with `name` live, flagged the Starter where asked.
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

    @Test("a layout keep onto the Starter is refused, by its reason")
    func starterRefuses() throws {
        let core = try core(starter: true)
        let leaf = try #require(modeKeep(core))
        #expect(leaf.notKeepable == .builtInStarter)
        #expect(try core.profiles.read(name: "Desk").spaceModes["1"] == .bsp)
    }

    @Test("the same keep onto the user's own profile lands")
    func ownProfileKeeps() throws {
        let core = try core(starter: false)
        let leaf = try #require(modeKeep(core))
        #expect(leaf.notKeepable == nil)
        let stored = try core.profiles.read(name: "Desk")
        #expect(stored.spaceModes["1"] == .monocle)
    }

    @Test("the change report names the reason before any keep")
    func reportNamesTheReason() throws {
        let core = try core(starter: true)
        let mode = KeepFixture.report(
            core,
            "set_mode",
            [.string("1"), .string("monocle")]
        )
        let leaf = try #require(KeepFixture.leaf(mode, "/space_modes"))
        #expect(leaf.notKeepable == .builtInStarter)
    }

    /// A live change on the Starter keeps its row and its revert:
    /// only the keep is refused, which Save as New stands in for.
    @Test("a live change on the Starter is listed and reverts")
    func starterRevertStands() throws {
        let core = try core(starter: true)
        let stored = core.tiler.settings.borderStyle.width
        _ = core.execute("border.set_width", args: [.number(9)])
        let unsaved = try #require(core.unsavedLiveSettings())
        #expect(!unsaved.leaves.isEmpty)
        let response = core.execute(
            KiwiCore.revertSettingsCommand,
            args: [.string("/settings/border/width")]
        )
        #expect(response.isSuccess)
        #expect(core.tiler.settings.borderStyle.width == stored)
    }
}
