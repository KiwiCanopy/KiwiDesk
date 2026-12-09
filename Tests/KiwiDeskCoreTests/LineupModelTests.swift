import Foundation
import Testing

@testable import KiwiDeskCore

private func slot(_ count: Int, _ number: Int, _ area: Int = 0)
    -> ScreenSlotKey
{
    ScreenSlotKey(count: count, number: number, areaID: area)!
}

private func lineup(
    _ name: String,
    count: Int = 2,
    _ cells: [ScreenSlotKey: SpaceID]
) -> Lineup {
    Lineup(name: name, count: count, cells: cells)!
}

/// The stored `lineups` key (#3821 rulings 4, 16): the count once,
/// cells `N` or `N#id`, a strict decoder, and an older profile that
/// holds none.
@Suite("Lineup stored shape (#3821)")
struct LineupCodingTests {
    private func decode(_ json: String) throws -> Lineup {
        try JSONDecoder().decode(Lineup.self, from: Data(json.utf8))
    }

    @Test("a lineup round-trips through the encoder")
    func roundTrips() throws {
        var work = lineup(
            "Work",
            [slot(2, 1): SpaceID("1"), slot(2, 2, 1): SpaceID("4")]
        )
        work.icon = "briefcase"
        let data = try JSONEncoder().encode(work)
        let object =
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(object?["count"] as? Int == 2)
        #expect(
            object?["spaces"] as? [String: String]
                == ["1": "1", "2#1": "4"]
        )
        #expect(try JSONDecoder().decode(Lineup.self, from: data) == work)
    }

    @Test("a cell that is no N or N#id refuses")
    func badCellRefuses() {
        #expect(throws: DecodingError.self) {
            try decode(#"{"name":"W","count":2,"spaces":{"2/1":"1"}}"#)
        }
    }

    @Test("a Space in two cells refuses")
    func spaceTwiceRefuses() {
        #expect(throws: DecodingError.self) {
            try decode(
                #"{"name":"W","count":2,"spaces":{"1":"1","2":"1"}}"#
            )
        }
    }

    @Test("a nameless lineup refuses")
    func namelessRefuses() {
        #expect(throws: DecodingError.self) {
            try decode(#"{"name":"","count":1,"spaces":{}}"#)
        }
    }

    @Test("a profile refuses two lineups of one name")
    func duplicateNameRefuses() throws {
        var profile = Profile(
            name: "P",
            monitorSets: [MonitorSet(monitors: ["A:100x100"])],
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.lineups = [
            lineup("Work", [slot(2, 1): SpaceID("1")]),
            lineup("Work", [slot(2, 2): SpaceID("2")]),
        ]
        let data = try JSONEncoder().encode(profile)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Profile.self, from: data)
        }
    }

    @Test("a profile with no lineups reads nil, and keeps them")
    func profileCarriesLineups() throws {
        var profile = Profile(
            name: "P",
            monitorSets: [MonitorSet(monitors: ["A:100x100"])],
            spaceModes: [:],
            settings: TilingSettings()
        )
        let bare = try JSONDecoder().decode(
            Profile.self,
            from: JSONEncoder().encode(profile)
        )
        #expect(bare.lineups == nil)
        profile.lineups = [lineup("Work", [slot(2, 1): SpaceID("1")])]
        let kept = try JSONDecoder().decode(
            Profile.self,
            from: JSONEncoder().encode(profile)
        )
        #expect(kept.lineups == profile.lineups)
    }
}

/// The session layer over the stored list (#3821 ruling 15).
@Suite("Lineup store (#3821)")
struct LineupStoreTests {
    private let work = lineup("Work", [slot(2, 1): SpaceID("1")])
    private let mail = lineup("Mail", [slot(2, 2): SpaceID("2")])

    @Test("a declaration replaces its stored name in place")
    func defineReplacesInPlace() {
        var store = LineupStore()
        store.stored = [work, mail]
        let other = lineup("Work", [slot(2, 2): SpaceID("5")])
        store.define(other)
        #expect(store.effective == [other, mail])
        #expect(store.stored == [work, mail])
    }

    @Test("a delete hides a stored lineup until the session resets")
    func deleteHidesUntilReset() {
        var store = LineupStore()
        store.stored = [work, mail]
        let first = store.delete("Work")
        let second = store.delete("Work")
        #expect(first)
        #expect(!second)
        #expect(store.effective == [mail])
        store.resetSession()
        #expect(store.effective == [work, mail])
    }

    @Test("a declaration outlives a stored list replaced under it")
    func declarationOutlivesApply() {
        var store = LineupStore()
        store.define(work)
        store.stored = [mail]
        #expect(store.effective == [mail, work])
    }

    @Test("a rewrite reaches the stored and the declared lineups")
    func rewriteReachesBoth() {
        var store = LineupStore()
        store.stored = [work]
        store.define(mail)
        store.rewrite { $0.removeSpace(SpaceID("1")) }
        store.rewrite { $0.removeSpace(SpaceID("2")) }
        // Both survive the rewrite, or the check below reads nothing.
        #expect(store.effective.map(\.name) == [work.name, mail.name])
        #expect(store.effective.allSatisfy { $0.cells.isEmpty })
    }
}

/// Every writer that renames, deletes or merges keeps each lineup
/// valid (#3821 ruling 17): one test per writer.
@Suite("Lineup writers (#3821)")
struct LineupWriterTests {
    private func config() -> GuiConfig {
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.lineups = [
            lineup("Work", [slot(2, 1): SpaceID("1"), slot(2, 2): "2"])
        ]
        return config
    }

    @Test("a Space rename renames its cell")
    func renameFollows() {
        var config = config()
        let renamed = config.renameSpace(
            from: SpaceID("1"),
            to: SpaceID("9")
        )
        #expect(renamed)
        #expect(config.lineups[0].cell(of: SpaceID("9")) == slot(2, 1))
        #expect(config.lineups[0].cell(of: SpaceID("1")) == nil)
    }

    @Test("a rename onto a Space with a cell keeps it one cell")
    func renameKeepsOneCell() {
        var work = lineup("W", [slot(2, 1): "1", slot(2, 2): "2"])
        work.renameSpace(from: SpaceID("1"), to: SpaceID("2"))
        #expect(work.cells == [slot(2, 2): SpaceID("2")])
    }

    @Test("a Space delete drops its cell, and a restore puts it back")
    func removeAndRestore() {
        var config = config()
        let before = config
        config.removeSpace(SpaceID("2"))
        #expect(config.lineups[0].cells == [slot(2, 1): SpaceID("1")])
        #expect(!config.carriesOverrides(SpaceID("2")))
        config.restoreSpace(SpaceID("2"), from: before)
        #expect(config.lineups == before.lineups)
        // A cell alone asks no confirmation, as the bar's Delete.
        #expect(!config.carriesOverrides(SpaceID("2")))
    }

    @Test("a profile drops the cells of Spaces it no longer lists")
    func unpinUnlistedDropsCells() {
        var profile = Profile(
            name: "P",
            monitorSets: [MonitorSet(monitors: ["A:100x100"])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.lineups = config().lineups
        profile.unpinUnlisted()
        #expect(profile.lineups?[0].cells == [slot(2, 1): SpaceID("1")])
    }

    @Test("the live-write door's Space removal drops its cell")
    func liveRemovalDropsCell() {
        var profile = Profile(
            name: "P",
            monitorSets: [MonitorSet(monitors: ["A:100x100"])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.lineups = config().lineups
        profile.apply(.removeSpace(SpaceID("1")), monitors: [])
        #expect(profile.lineups?[0].cells == [slot(2, 2): SpaceID("2")])
    }

    @Test("forgetting a count forgets its lineups")
    func forgetCountForgets() {
        var profile = Profile(
            name: "P",
            monitorSets: [MonitorSet(monitors: ["A"])],
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.lineups =
            config().lineups
            + [lineup("Solo", count: 1, [slot(1, 1): "1"])]
        let forgot = profile.forgetArrangement(count: 2)
        #expect(forgot)
        #expect(profile.lineups?.map(\.name) == ["Solo"])
    }

    @Test("a live Space delete drops its cell from every layer")
    @MainActor
    func liveDeleteDropsCell() {
        let core = makeTestCore()
        for id in ["1", "2"] {
            core.state.workspaces.ensureSpace(SpaceID(id))
        }
        core.state.workspaces.activate(SpaceID("1"))
        core.lineups.stored = config().lineups
        core.lineups.define(lineup("Mine", [slot(2, 1): "2"]))
        let reply = core.execute("delete_space", args: [.string("2")])
        #expect(reply.isSuccess)
        #expect(
            core.lineups.effective.map(\.name)
                == config().lineups.map(\.name) + ["Mine"]
        )
        for lineup in core.lineups.effective {
            #expect(lineup.cell(of: SpaceID("2")) == nil, "\(lineup.name)")
        }
    }
}
