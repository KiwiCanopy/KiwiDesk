import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Under a `gui.json`, a `set_*` call in `init.lua` lasts until the
/// load re-applies the live profile; the row names the file
/// `KeepJudge` says holds the winning value (#3615).
@Suite("Lua value overridden under gui.json (#3615)", .serialized)
@MainActor
struct LuaOverrideGuiManagedTests {
    private let screen = Display(
        id: DisplayID(900_616),
        name: "Desk",
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )

    private func core() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-lua-gui-\(UUID().uuidString)")
        )
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        try core.guiConfigStore.save(GuiConfig())
        core.state.workspaces.upsertDisplay(screen)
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

    private func rows(_ core: KiwiCore) -> [String: String] {
        var named: [String: String] = [:]
        for issue in core.configIssues {
            if case .luaOverridden(let setting) = issue.kind {
                named[setting] = issue.source
            }
        }
        return named
    }

    private static let ratioLua = "bsp.set_ratio_h(0.7)"

    /// A profile-scoped leaf names the profile's own file.
    @Test func profileLeafNamesTheProfile() throws {
        let core = try core()
        try load(core, Self.ratioLua)
        try #require(core.isGuiManaged)
        try #require(rows(core).isEmpty)
        var profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false
        )
        profile.settings.bsp.splitRatioH = 0.4
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, Self.ratioLua)
        #expect(rows(core) == ["layout.bsp.ratio_h": "desk.json"])
    }

    /// With no profile live, `gui.json`'s structured apply is what
    /// replaces a rule value Lua set.
    @Test func sidecarRuleNamesTheSidecar() throws {
        let core = try core()
        try load(core, #"KiwiDesk.set_focus_wrap("off")"#)
        try #require(core.isGuiManaged)
        try #require(core.profiles.currentName == nil)
        #expect(rows(core) == ["focus_wrap": "gui.json"])
    }

    /// The value in effect is the profile's own, so its file is named
    /// and the shared value Lua set is no second row (#4461).
    @Test func ownValueNamesTheProfile() throws {
        let core = try core()
        try applyDesk(core, wrap: .thisScreen)
        try load(core, #"KiwiDesk.set_focus_wrap("off")"#)
        #expect(rows(core) == ["focus_wrap": "desk.json"])
    }

    /// Control: the profile's own value is the one Lua set.
    @Test func ownValueEqualToLuaIsSilent() throws {
        let core = try core()
        try applyDesk(core, wrap: .off)
        try load(core, #"KiwiDesk.set_focus_wrap("off")"#)
        #expect(rows(core).isEmpty)
    }

    /// Its nil twin: Lua and the profile both turn the gesture off, so
    /// no document but the one before the load holds it.
    @Test func ownUnbindEqualToLuaIsSilent() throws {
        let core = try core()
        var off = LayerGestures()
        off[KeyLayer.defaultName][GestureKey(.tap3)] = .unbound
        try applyDesk(core, wrap: nil, gesture: off)
        // Under a second name, or the scan hands Lua the whole config.
        try load(core, "local g = gesture\ng.unbind(\"tap3\", \"\")")
        try #require(core.isGuiManaged)
        #expect(rows(core).isEmpty)
    }

    /// No file holds the gesture, so the load clears it; what it
    /// followed is the shared value (#4482).
    @Test func clearedGestureNamesTheSidecar() throws {
        let core = try core()
        try applyDesk(core, wrap: nil)
        try load(
            core,
            "local g = gesture\n"
                + #"g.bind("tap5", "control", "KiwiDesk.cycle_mode()")"#
        )
        try #require(core.isGuiManaged)
        #expect(rows(core) == ["gesture[default.tap5:control]": "gui.json"])
    }

    private func applyDesk(
        _ core: KiwiCore,
        wrap: FocusWrap?,
        gesture: LayerGestures? = nil
    ) throws {
        try load(core, "")
        var profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false
        )
        profile.focusWrap = wrap
        profile.gesture = gesture
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
    }

    /// A float guess Lua sets is read off the base it declared, not
    /// the live guess the load keeps until its tail.
    @Test func floatGuessNamesTheSidecar() throws {
        let core = try core()
        let lua = "KiwiDesk.set_float_automatically(false)"
        try load(core, lua)
        try load(core, lua)
        #expect(rows(core) == ["float_automatically": "gui.json"])
    }

    /// Control: a live guess Lua never set lists nothing.
    @Test func keptGuessIsSilent() throws {
        let core = try core()
        let lua = "kiwishelf.set_dim_factor(0.3)"
        try load(core, lua)
        core.installFloatRules(
            FloatRules([], guess: FloatGuess(enabled: false))
        )
        try load(core, lua)
        try #require(core.eventLoop.floatRules.guess.enabled)
        #expect(rows(core).isEmpty)
    }

    /// Control: Lua putting the value `gui.json` stores is silent.
    @Test func sidecarSameValueIsSilent() throws {
        let core = try core()
        var config = GuiConfig()
        config.focusWrap = .off
        try core.guiConfigStore.save(config)
        try load(core, #"KiwiDesk.set_focus_wrap("off")"#)
        try #require(core.focusWrap.mode == .off)
        #expect(rows(core).isEmpty)
    }

    /// A look leaf a following profile wears names the shared look's
    /// file.
    @Test func sharedLookNamesTheSidecar() throws {
        let core = try core()
        let lua = "kiwishelf.set_dim_factor(0.3)"
        try load(core, lua)
        var profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false
        )
        // The follower's copy beside `gui.json`'s, as a look write
        // stamps both.
        profile.settings.kiwishelf.dimFactor = 0.6
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try #require(core.liveWearsSharedLook)
        var config = try #require(core.guiConfigStore.load())
        var look = try #require(config.look)
        look.style["kiwishelf.dim_factor"] = .number(0.6)
        config.look = look
        try core.guiConfigStore.save(config)
        try load(core, lua)
        #expect(rows(core) == ["kiwishelf.dim_factor": "gui.json"])
    }

    /// Control: the profile storing Lua's own value is silent.
    @Test func sameValueIsSilent() throws {
        let core = try core()
        try load(core, Self.ratioLua)
        let profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false
        )
        try #require(profile.settings.bsp.splitRatioH == 0.7)
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        // A live change since, so only the equal stored value keeps
        // the leaf silent.
        core.tiler.settings.bsp.splitRatioH = 0.5
        try load(core, Self.ratioLua)
        #expect(rows(core).isEmpty)
    }
}
