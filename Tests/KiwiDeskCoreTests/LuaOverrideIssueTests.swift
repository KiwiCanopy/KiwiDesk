import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A value `init.lua` sets that the live profile replaces at the
/// config load is one Config Issues row per leaf, named by its JSON
/// key and sourced to the file that won (#3615). Driven through
/// `loadConfig`, each case beside the control that keeps it silent.
@Suite("Lua value overridden by the stored config (#3615)", .serialized)
@MainActor
struct LuaOverrideIssueTests {
    private let screen = Display(
        id: DisplayID(900_615),
        name: "Desk",
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )

    private func core() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-lua-over-\(UUID().uuidString)")
        )
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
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

    /// Saves and loads a profile of the live setup whose dim factor
    /// is `dim`.
    private func liveProfile(_ core: KiwiCore, dim: CGFloat) throws {
        var profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false,
            creating: true
        )
        profile.settings.kiwishelf.dimFactor = dim
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
    }

    private func overridden(_ core: KiwiCore) -> [ConfigIssue] {
        core.configIssues.filter {
            if case .luaOverridden = $0.kind { return true }
            return false
        }
    }

    private static let dimLua = "kiwishelf.set_dim_factor(0.3)"

    @Test func profileOverrideIsReported() throws {
        let core = try core()
        try load(core, Self.dimLua)
        try #require(overridden(core).isEmpty)
        try liveProfile(core, dim: 0.6)
        try load(core, Self.dimLua)
        let rows = overridden(core)
        #expect(
            rows == [
                ConfigIssue(
                    source: "desk.json",
                    kind: .luaOverridden(setting: "kiwishelf.dim_factor")
                )
            ]
        )
        // The profile's value is the one live, which is the case.
        #expect(core.tiler.settings.kiwishelf.dimFactor == 0.6)
    }

    /// Control: the same value on both sides is nothing to report.
    @Test func equalValueIsSilent() throws {
        let core = try core()
        try load(core, Self.dimLua)
        try liveProfile(core, dim: 0.3)
        // A live change since, so the run moves the leaf and only
        // the equal stored value keeps it silent.
        core.tiler.settings.kiwishelf.dimFactor = 0.5
        try load(core, Self.dimLua)
        #expect(overridden(core).isEmpty)
    }

    /// Control: a value Lua never set is the profile's alone.
    @Test func leafLuaLeavesIsSilent() throws {
        let core = try core()
        let other = "KiwiDesk.set_gap_global(7)"
        try load(core, other)
        try #require(!core.isGuiManaged)
        try liveProfile(core, dim: 0.6)
        try load(core, other)
        #expect(overridden(core).isEmpty)
    }

    /// Lua setting the default answers alike on the first load and
    /// a reload, which start from different values.
    @Test func defaultValueIsSilentOnEveryLoad() throws {
        let core = try core()
        let lua = "kiwishelf.set_dim_factor(\(KiwiShelf().dimFactor))"
        try load(core, lua)
        try liveProfile(core, dim: 0.6)
        try load(core, lua)
        #expect(overridden(core).isEmpty)
        try load(core, lua)
        #expect(overridden(core).isEmpty)
    }

    /// A layout Lua sets for a Space the profile also lays out is
    /// a row by the Space's id.
    @Test func spaceLayoutIsReported() throws {
        let core = try core()
        let lua = #"KiwiDesk.set_mode("1", "stack")"#
        try load(core, lua)
        try #require(!core.isGuiManaged)
        var profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false,
            creating: true
        )
        try #require(profile.declaredSpaces.contains(SpaceID("1")))
        profile.spaceModes[SpaceID("1")] = .monocle
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, lua)
        #expect(
            overridden(core).map(\.kind) == [
                .luaOverridden(setting: "space_modes[1]")
            ]
        )
    }

    /// Control: the float guess the reset keeps is no Lua value, so
    /// a profile's own guess lists nothing on any reload.
    @Test func keptGuessIsSilent() throws {
        let core = try core()
        let lua = "KiwiDesk.set_gap_global(7)"
        try load(core, lua)
        var profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false,
            creating: true
        )
        profile.floatAutomatically = false
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, lua)
        try #require(!core.eventLoop.floatRules.guess.enabled)
        try load(core, lua)
        #expect(overridden(core).isEmpty)
    }

    /// A Lua-owned config's rule global counts as Lua's, and the
    /// row names the rule by its root and key.
    @Test func ruleGlobalIsReported() throws {
        let core = try core()
        let lua = #"app_rules = { ["com.example.mail"] = "2" }"#
        try load(core, lua)
        try #require(!core.isGuiManaged)
        try #require(overridden(core).isEmpty)
        var profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false,
            creating: true
        )
        profile.appRules = AppRuleOverride(rules: [
            "com.example.mail": SpaceID("3")
        ])
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, lua)
        #expect(
            overridden(core) == [
                ConfigIssue(
                    source: "desk.json",
                    kind: .luaOverridden(
                        setting: "app_rules[com.example.mail]"
                    )
                )
            ]
        )
    }

    /// Control: with no profile live, Lua's value stands.
    @Test func noProfileIsSilent() throws {
        let core = try core()
        try load(core, Self.dimLua)
        #expect(overridden(core).isEmpty)
        core.tiler.settings.kiwishelf.dimFactor = 0.5
        try load(core, Self.dimLua)
        #expect(overridden(core).isEmpty)
        #expect(core.tiler.settings.kiwishelf.dimFactor == 0.3)
    }

    /// A reload names the row once, and publishes nothing new.
    @Test func reloadRepeatsNothing() throws {
        let core = try core()
        try load(core, Self.dimLua)
        try liveProfile(core, dim: 0.6)
        try load(core, Self.dimLua)
        var published = 0
        core.onConfigIssuesChange = { _ in published += 1 }
        try load(core, Self.dimLua)
        #expect(overridden(core).count == 1)
        #expect(published == 0)
    }

    /// Each leaf is its own row; a line `init.lua` drops takes its
    /// row with it.
    @Test func oneRowPerLeaf() throws {
        let core = try core()
        let two = Self.dimLua + "\nKiwiDesk.set_gap_global(7)"
        try load(core, two)
        var profile = core.buildProfile(
            name: "desk",
            modes: nil,
            isStarterSetup: false,
            creating: true
        )
        profile.settings.kiwishelf.dimFactor = 0.6
        profile.settings.gapsGlobal = Gaps()
        _ = try core.saveProfile(profile)
        core.apply(profile: profile, cause: .explicit)
        try load(core, two)
        let names = Set(
            overridden(core).compactMap { issue -> String? in
                guard case .luaOverridden(let name) = issue.kind
                else { return nil }
                return name
            }
        )
        #expect(names.contains("kiwishelf.dim_factor"))
        #expect(names.contains { $0.hasPrefix("gap.global") })
        #expect(names.count == overridden(core).count)
        try load(core, "KiwiDesk.set_gap_global(7)")
        #expect(overridden(core).count == names.count - 1)
        #expect(
            !overridden(core).contains {
                $0.kind == .luaOverridden(setting: "kiwishelf.dim_factor")
            }
        )
    }
}
