import Foundation
import Testing

@testable import KiwiDeskCore

/// `define_lineup` is a session declaration `init.lua` makes on
/// every load (#3821 ruling 15), and the ownership scan sees it as a
/// setting, as it does the lens verbs (ruling 19, #3317).
@Suite("Lineup Lua declarations (#3821)", .serialized)
@MainActor
struct LineupLuaTests {
    private func load(_ source: String, into core: KiwiCore) throws {
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        try source.write(to: core.configURL, atomically: true, encoding: .utf8)
        core.loadConfig()
    }

    @Test("a load declares the lineup, and the next load forgets it")
    func loadDeclaresAndReloadForgets() throws {
        let core = makeTestCore()
        try load(
            """
            KiwiDesk.define_lineup("Work", { ["1/1"] = "1" },
                { icon = "briefcase" })
            """,
            into: core
        )
        let work = try #require(core.lineups.effective.named("Work"))
        #expect(work.icon == "briefcase")
        #expect(core.lineups.stored.isEmpty)
        try load("-- nothing\n", into: core)
        #expect(core.lineups.effective.isEmpty)
    }

    @Test("a refusal returns nil and the message to Lua")
    func refusalReturnsMessage() throws {
        let core = makeTestCore()
        try load(
            """
            local ok, err = KiwiDesk.define_lineup("W",
                { ["1/1"] = "1", ["2/1"] = "2" })
            KiwiDesk.define_lineup(tostring(ok) .. ":" .. tostring(err),
                { ["1/1"] = "3" })
            """,
            into: core
        )
        let names = core.lineups.effective.map(\.name)
        #expect(names.count == 1)
        #expect(names.first?.hasPrefix("nil:a lineup takes one") == true)
    }

    @Test("the ownership scan reads the lineup verbs as settings")
    func verbsDeclareSettings() {
        for line in [
            #"KiwiDesk.define_lineup("W", { ["1/1"] = "1" })"#,
            #"KiwiDesk.delete_lineup("W")"#,
            #"KiwiDesk.delete_lineup "W""#,
        ] {
            #expect(ManagedConfig.declaresManagedSettings(line), "\(line)")
            #expect(!ManagedConfig.hasForeignCode(line), "\(line)")
        }
        for line in [
            #"my_KiwiDesk.define_lineup("W", {})"#,
            #"KiwiDesk.define_lineup_x("W", {})"#,
            #"-- KiwiDesk.define_lineup("W", {})"#,
        ] {
            #expect(!ManagedConfig.declaresManagedSettings(line), "\(line)")
        }
    }
}
