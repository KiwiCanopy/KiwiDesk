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
        var profile = core.buildProfile(name: "desk", modes: nil)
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
        try load(core, Self.dimLua)
        #expect(overridden(core).isEmpty)
    }

    /// Control: a value Lua never set is the profile's alone.
    @Test func leafLuaLeavesIsSilent() throws {
        let core = try core()
        try load(core, "-- nothing")
        try liveProfile(core, dim: 0.6)
        try load(core, "-- nothing")
        #expect(overridden(core).isEmpty)
    }

    /// Control: with no profile live, Lua's value stands.
    @Test func noProfileIsSilent() throws {
        let core = try core()
        try load(core, Self.dimLua)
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
        var profile = core.buildProfile(name: "desk", modes: nil)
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

    /// Only the load reports: a profile applied after it, as a
    /// Desktop binding or a screen change would, adds no row.
    @Test func laterApplyIsNoOverride() throws {
        let core = try core()
        try load(core, Self.dimLua)
        try #require(overridden(core).isEmpty)
        var other = core.buildProfile(name: "other", modes: nil)
        other.settings.kiwishelf.dimFactor = 0.8
        _ = try core.saveProfile(other)
        core.apply(profile: other, cause: .event)
        #expect(core.tiler.settings.kiwishelf.dimFactor == 0.8)
        #expect(overridden(core).isEmpty)
    }
}
