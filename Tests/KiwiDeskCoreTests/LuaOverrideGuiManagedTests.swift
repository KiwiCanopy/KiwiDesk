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
        var profile = core.buildProfile(name: "desk", modes: nil)
        profile.settings.bsp.splitRatioH = 0.4
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, Self.ratioLua)
        #expect(rows(core) == ["layout.bsp.ratio_h": "desk.json"])
    }

    /// Control: the profile storing Lua's own value is silent.
    @Test func sameValueIsSilent() throws {
        let core = try core()
        try load(core, Self.ratioLua)
        let profile = core.buildProfile(name: "desk", modes: nil)
        try #require(profile.settings.bsp.splitRatioH == 0.7)
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, Self.ratioLua)
        #expect(rows(core).isEmpty)
    }
}
