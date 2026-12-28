import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A landed draft commit stores its Space list in `gui.json` itself,
/// so a later refusal in the same Save leaves no deleted Space for
/// the next boot to seed (#4071).
@Suite("A draft commit mirrors the Space list (#4071)", .serialized)
@MainActor
struct DraftSpaceMirrorTests {
    private let kept: [SpaceID] = ["1", "2"]

    private func makeCore() throws -> KiwiCore {
        let core = makeTestCore()
        core.onLog = { _ in }
        var config = GuiConfig()
        config.spaces = ["1", "2", "3"]
        try core.guiConfigStore.save(config)
        try core.profiles.save(
            Profile(
                name: "Desk",
                monitorSets: [MonitorSet(monitors: [])],
                spaces: config.spaces,
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        for id in config.spaces { core.state.workspaces.ensureSpace(id) }
        return core
    }

    private func commit(_ core: KiwiCore) throws {
        var config = core.guiConfigSeed()
        config.spaces = kept
        try core.commitDraft(
            config,
            toProfile: "Desk",
            applyingModesFor: [],
            liveRenames: [:]
        )
    }

    @Test("a deleted Space leaves gui.json and stays gone")
    func deletedSpaceLeaves() throws {
        let core = try makeCore()
        try commit(core)
        #expect(core.guiConfigStore.load()?.spaces == kept)
        core.loadConfig()
        #expect(core.state.workspaces["3"] == nil)
    }

    @Test("a temporary Space stays out of the list")
    func temporaryStaysOut() throws {
        let core = try makeCore()
        core.state.workspaces.ensureSpace("tmp")
        try #require(core.isTemporary("tmp"))
        try commit(core)
        #expect(core.state.workspaces["tmp"] != nil)
        #expect(core.guiConfigStore.load()?.spaces == kept)
    }

    @Test("a held Space stays out of the list")
    func heldStaysOut() throws {
        let desk = HeldSpaceDesk()
        let core = try desk.docked()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([desk.builtIn]))
        let held = Set(core.state.heldSpaces.keys)
        try #require(!held.isEmpty)
        let name = try #require(core.profiles.currentName)

        try core.commitDraft(
            core.guiConfigSeed(),
            toProfile: name,
            applyingModesFor: [],
            liveRenames: [:]
        )

        let stored = try #require(core.guiConfigStore.load()).spaces
        #expect(!stored.isEmpty)
        #expect(held.isDisjoint(with: stored))
    }

    /// `Other` holds the connected screens and takes no write, so the
    /// claim throws after the profile landed.
    @Test("a failed claim mirrors the list too")
    func failedClaimMirrors() throws {
        let core = makeTestCore()
        core.onLog = { _ in }
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
        var config = GuiConfig()
        config.spaces = ["1", "2", "3"]
        try core.guiConfigStore.save(config)
        for name in ["Other", "Desk"] {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                    spaces: config.spaces,
                    spaceModes: [:],
                    settings: TilingSettings()
                )
            )
        }
        core.loadConfig()
        try #require(core.profiles.currentName == "Desk")
        let other = try core.profiles.fileURL(name: "Other").path
        try FileManager.default.setAttributes(
            [.immutable: true],
            ofItemAtPath: other
        )
        defer {
            try? FileManager.default.setAttributes(
                [.immutable: false],
                ofItemAtPath: other
            )
        }

        #expect(throws: ProfileClaimFailed.self) { try commit(core) }

        #expect(core.guiConfigStore.load()?.spaces == kept)
    }
}
