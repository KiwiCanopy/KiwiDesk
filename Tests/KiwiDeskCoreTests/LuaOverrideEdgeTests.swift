import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// #3615's rows at the edges of who won: shared rules under a live
/// profile, an app-wide value and a composed Standard.
@Suite("Lua value overridden: who won (#3615)", .serialized)
@MainActor
struct LuaOverrideEdgeTests {
    private let screen = Display(
        id: DisplayID(900_617),
        name: "Desk",
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )

    private func core(gui: GuiConfig? = GuiConfig()) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-lua-edge-\(UUID().uuidString)")
        )
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        if let gui { try core.guiConfigStore.save(gui) }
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

    /// A rule leaf a profile follows from `gui.json` names it, read
    /// off the rule snapshot.
    @Test func sharedRuleNamesTheSidecar() throws {
        var config = GuiConfig()
        config.focusWrap = .off
        let core = try core(gui: config)
        let lua = #"KiwiDesk.set_focus_wrap("this_screen")"#
        try load(core, lua)
        let profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false,
            creating: true
        )
        try #require(profile.focusWrap == nil)
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, lua)
        #expect(rows(core) == ["focus_wrap": "gui.json"])
    }

    /// Control: an app-wide value Lua sets stands for the session,
    /// the load putting `gui.json`'s back ahead of the run.
    @Test func appWideValueStands() throws {
        let core = try core()
        try load(core, "KiwiDesk.set_refusal_sound(true)")
        try load(core, "KiwiDesk.set_refusal_sound(true)")
        #expect(core.appWide.refusalSound)
        #expect(rows(core).isEmpty)
    }

    /// Under a composed Standard, its rules and the look it wears
    /// are `gui.json`'s; a value it builds in lists nothing.
    @Test func standardNamesOnlyStoredValues() throws {
        let core = try core()
        let lua = """
            KiwiDesk.set_focus_wrap("off")
            kiwishelf.set_dim_factor(0.3)
            bsp.set_ratio_h(0.7)
            """
        try load(core, lua)
        let composed = try #require(
            core.composeMonitorChangeFallback(
                displays: core.state.workspaces.allDisplays
            )
        )
        core.apply(composed: composed, forceRetile: true)
        try load(core, lua)
        try #require(core.profiles.currentStandard != nil)
        try #require(core.tiler.settings.bsp.splitRatioH != 0.7)
        #expect(
            rows(core) == [
                "focus_wrap": "gui.json",
                "kiwishelf.dim_factor": "gui.json",
            ]
        )
    }
}
