import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

@MainActor
private final class PausedRegistrar: HotkeyRegistrar {
    func register(
        keyCode: UInt32,
        modifiers: HotkeyModifiers,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? { 1 }
    func unregister(id: UInt32) {}
}

/// While Accessibility is off, `gui.json` globals stay saveable
/// (#516). The #335 gate exists to stop a *profile* recording a
/// degenerate 0-screen monitor set; none of the six global
/// fields has a monitor dependency, so it should never have
/// reached them — it did only because `saveGuiConfig` had one
/// caller and that caller sat behind the gate.
@Suite("Saving globals while paused", .serialized)
@MainActor
struct PausedGlobalsSaveTests {
    /// NOTE: this helper's `saveGuiConfig` runs `loadConfig()`,
    /// so tests built on it exercise a WARM core — the
    /// revoked-mid-session shape. The cold-paused shape (engine
    /// never started) is what the two tests below build by hand,
    /// and it is where the interesting failures live.
    private func makeModel() throws -> (SettingsModel, KiwiCore) {
        let core = makeTestCore(
            hotkeyRegistrar: PausedRegistrar()
        )
        try core.saveGuiConfig(GuiConfig(), keepingLiveModesExcept: [])
        return (makeTestModel(core: core), core)
    }

    /// A global edit: an app rule, which has no monitor
    /// dependency whatsoever.
    private func editGlobal(_ model: SettingsModel) {
        model.config.appRules["com.example.app"] = SpaceID("2")
    }

    /// A tiling edit, which a globals-only save must NOT claim.
    private func editTiling(_ model: SettingsModel) {
        model.config.settings.gapsGlobal.inner.horizontal += 7
    }

    @Test("a pending global routes Save away from the gate")
    func pausedGlobalEditOffersSave() throws {
        let (model, _) = try makeModel()
        model.coreHold = .permissionMissing
        editGlobal(model)
        #expect(model.globalsChanged)
        #expect(model.primarySaveAction == .saveGlobalsOnly)
    }

    /// With nothing global pending there is nothing this path
    /// could write, so the #335 gate correctly stays in force
    /// and its monitor tooltip is finally accurate.
    @Test("no global change leaves the profile gate in force")
    func pausedWithoutGlobalEditKeepsGate() throws {
        let (model, _) = try makeModel()
        model.coreHold = .permissionMissing
        editTiling(model)
        #expect(!model.globalsChanged)
        #expect(model.primarySaveAction != .saveGlobalsOnly)
        #expect(model.profileSaveBlockedReason != nil)
    }

    /// The raw-Lua and stored-profile verbs write no monitor set
    /// either, so they were never blocked and must not be
    /// rerouted.
    @Test("the two unblocked verbs are not rerouted")
    func unblockedVerbsKeepTheirAction() throws {
        let (model, _) = try makeModel()
        model.coreHold = .permissionMissing
        editGlobal(model)
        model.showLuaEditor = true
        #expect(model.primarySaveAction == .saveLua)
        model.showLuaEditor = false
        model.target = .storedProfile("whatever")
        #expect(model.primarySaveAction == .updateStoredProfile)
    }

    @Test("the save reaches disk while paused")
    func globalsReachDisk() throws {
        let (model, core) = try makeModel()
        model.coreHold = .permissionMissing
        editGlobal(model)
        model.saveGlobals(mergingLiveSpaces: true)
        #expect(
            core.loadGuiConfig().appRules["com.example.app"]
                == SpaceID("2")
        )
    }

    /// The partial-clean contract: a globals-only save clears
    /// the global half and NOTHING else. A blanket `reload()`
    /// here would throw away staged tiling edits this save never
    /// persisted — the trap that makes this its own method
    /// rather than a flag on `persist(named:)`.
    @Test("tiling edits survive and keep the footer dirty")
    func tilingStaysDirtyAfterGlobalsSave() throws {
        let (model, _) = try makeModel()
        model.coreHold = .permissionMissing
        editGlobal(model)
        editTiling(model)
        let staged = model.config.settings.gapsGlobal.inner
            .horizontal

        model.saveGlobals(mergingLiveSpaces: true)

        #expect(!model.globalsChanged)
        #expect(
            model.config.settings.gapsGlobal.inner.horizontal
                == staged
        )
        #expect(model.isDirty)
    }

    /// With only globals pending, the same save clears the
    /// footer outright.
    @Test("a globals-only edit ends clean")
    func globalsOnlyEditEndsClean() throws {
        let (model, _) = try makeModel()
        model.coreHold = .permissionMissing
        editGlobal(model)
        model.saveGlobals(mergingLiveSpaces: true)
        #expect(!model.isDirty)
    }

    /// The data-loss regression, caught in review before it
    /// shipped. `loadGuiConfig` overlays `spaces` from LIVE
    /// state; paused means the engine never started, so live
    /// holds only the boot default and the overlay would replace
    /// the authored list with ["1"]. Before #516 nothing could
    /// write gui.json while paused, so that only mis-displayed —
    /// a globals save would have PERSISTED it and destroyed the
    /// user's spaces on a fresh install or after a rebuild drops
    /// the TCC grant.
    ///
    /// Built deliberately without letting `loadConfig()` run:
    /// going through `core.saveGuiConfig` would start the engine
    /// and hide the very state under test.
    @Test("a paused save never overwrites the authored spaces")
    func pausedSaveKeepsAuthoredSpaces() throws {
        let directory =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwi-paused-spaces-\(UUID().uuidString)"
            )
        var authored = GuiConfig()
        authored.spaces = [SpaceID("work"), SpaceID("mail")]
        try GuiConfigStore(
            directory: directory,
            machine: directory.appendingPathComponent("machine")
        ).save(authored)

        let core = makeTestCore(
            configDirectory: directory,
            hotkeyRegistrar: PausedRegistrar()
        )
        // NO reload() and NO coreHold here on purpose.
        // `SettingsModel.init` seeds before the app ever calls
        // `setCoreHold`, so the first seed must already
        // be correct — an earlier cut of this fix gated on that
        // flag and the test hid the gap by re-seeding.
        let model = makeTestModel(core: core)

        #expect(
            model.config.spaces == [
                SpaceID("work"), SpaceID("mail"),
            ]
        )

        model.coreHold = .permissionMissing
        editGlobal(model)
        model.saveGlobals(mergingLiveSpaces: true)

        let onDisk = try #require(
            GuiConfigStore(
                directory: directory,
                machine: directory.appendingPathComponent("machine")
            ).load()
        )
        #expect(
            onDisk.spaces.contains(SpaceID("work")),
            "the paused save destroyed the authored space list"
        )
        #expect(onDisk.spaces.contains(SpaceID("mail")))
        // Exactly the authored list — not the authored list
        // PLUS the boot default. The freshness net appends every
        // live space the staged list lacks, so on a cold paused
        // boot it would graft "1" on and the saved list would
        // grow one junk entry per save. Found by a probe after
        // the seed fix looked complete.
        #expect(onDisk.spaces.map(\.raw) == ["work", "mail"])
    }

    /// A cold paused save must not start the engine.
    ///
    /// `saveGuiConfig` reloads the config, and on a cold paused
    /// boot that reload would be the session's FIRST: it creates
    /// the Lua VM and runs the user's init.lua, registers Carbon
    /// hotkeys — which need no Accessibility grant and so would
    /// genuinely fire — applies a profile against an empty
    /// display set, and retiles. All while the dashboard shows
    /// "Window management is paused". Writing the store directly
    /// keeps that contract; `core.start()` picks the file up when
    /// permission arrives.
    @Test("a cold paused save does not start the engine")
    func coldPausedSaveDoesNotStartTheEngine() throws {
        let directory =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwi-cold-paused-\(UUID().uuidString)"
            )
        var authored = GuiConfig()
        authored.spaces = [SpaceID("work")]
        try GuiConfigStore(
            directory: directory,
            machine: directory.appendingPathComponent("machine")
        ).save(authored)

        let core = makeTestCore(
            configDirectory: directory,
            hotkeyRegistrar: PausedRegistrar()
        )
        let model = makeTestModel(core: core)
        model.coreHold = .permissionMissing
        #expect(core.lua == nil, "fixture is not a cold core")

        editGlobal(model)
        model.saveGlobals(mergingLiveSpaces: true)

        #expect(
            core.lua == nil,
            "the paused save started the config engine"
        )
        let onDisk = try #require(
            GuiConfigStore(
                directory: directory,
                machine: directory.appendingPathComponent("machine")
            ).load()
        )
        #expect(onDisk.appRules["com.example.app"] != nil)
    }

    /// A Lua-owned config has no sidecar baseline, and
    /// `globalsChanged` reports true for an unknown baseline —
    /// so without the `savedSidecar != nil` guard this offered
    /// the globals Save with nothing pending, and writing it
    /// would create gui.json and seize ownership from init.lua
    /// outside the sanctioned adopt path.
    @Test("a Lua-owned config is not offered the globals save")
    func luaOwnedConfigKeepsItsOwnAction() throws {
        let directory =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwi-paused-lua-\(UUID().uuidString)"
            )
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        try "print('hello')".write(
            to: directory.appendingPathComponent("init.lua"),
            atomically: true,
            encoding: .utf8
        )
        let core = makeTestCore(
            configDirectory: directory,
            hotkeyRegistrar: PausedRegistrar()
        )
        let model = makeTestModel(core: core)
        model.coreHold = .permissionMissing
        model.reload()

        #expect(!core.isGuiManaged)
        #expect(model.savedSidecar == nil)
        #expect(model.primarySaveAction != .saveGlobalsOnly)
    }

    /// `spaces` is one of the six, and its freshness net has to
    /// run on this path too: a space that appeared live while
    /// the dashboard sat open must not be pruned by the save —
    /// nor written, since one a command made is temporary (#1790).
    @Test("the space freshness net still runs")
    func liveSpacesAreMerged() throws {
        let (model, core) = try makeModel()
        // A profile live, so a Space a command makes is temporary.
        core.execute("save_profile", args: [.string("p")])
        // The page follows the profile now live, or the Save refuses.
        model.reload()
        model.coreHold = .permissionMissing
        _ = core.execute(
            "create_space",
            args: [.string("scratch")]
        )
        // A live Space a source declares — the net's own subject.
        core.state.workspaces.ensureSpace(SpaceID("net"))
        core.initDeclaredSpaces.insert(SpaceID("net"))
        editGlobal(model)
        model.saveGlobals(mergingLiveSpaces: true)
        #expect(core.state.workspaces[SpaceID("scratch")] != nil)
        #expect(core.isTemporary(SpaceID("scratch")))
        // The stored list, not `loadGuiConfig()`, whose overlay
        // answers from live (guard-prover).
        let stored = core.guiConfigStore.load()?.spaces ?? []
        #expect(!stored.contains(SpaceID("scratch")))
        #expect(stored.contains(SpaceID("net")))
    }
}
