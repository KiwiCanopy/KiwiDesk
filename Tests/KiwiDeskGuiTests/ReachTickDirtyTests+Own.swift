import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// "All profiles" taken off with no value changed (#4448).
extension ReachTickDirtyTests {
    /// Every family but the shortcuts, whose copies follow (#4299).
    nonisolated static let owning = rows.filter { $0.family != .key }

    /// Work's own value on the page's base, so a tick moves no value.
    private func equalModel(
        _ row: Row,
        work: (inout Profile) -> Void = { _ in }
    ) throws -> SettingsModel {
        try model(
            base: {
                sharedRule(row, &$0)
                if row.family == .tile { $0.tileRules = [Self.mail] }
            },
            work: work
        )
    }

    /// Unticking alone makes the value Work's own (#4448), and the page
    /// says so once it is saved and read again.
    @Test("All profiles taken off is kept and shown", arguments: owning)
    func untickIsKept(_ row: Row) throws {
        let model = try equalModel(row)
        #expect(!model.isDirty)
        let shared = try #require(model.reading(row.family, row.subject))
        #expect(shared.shared)
        model.setAllProfiles(row.family, row.subject, false)
        for name in ["Home", "Away"] {
            model.setProfile(row.family, row.subject, name, false)
        }
        #expect(model.isDirty)
        let listed = SettingsDiffRowSource.rows(for: model)
        #expect(listed.count == 1, "\(listed.map(\.label))")
        #expect(listed.first?.oldValue == RuleReachWords.allProfiles)

        model.updateActiveProfile()
        model.reload()
        #expect(!model.isDirty)
        let own = try #require(model.reading(row.family, row.subject))
        #expect(!own.shared)
        #expect(own.users == ["Work"])
        #expect(own.ownIsShared == ["Home", "Away"])

        model.setAllProfiles(row.family, row.subject, true)
        #expect(model.isDirty)
        model.updateActiveProfile()
        model.reload()
        #expect(
            try #require(model.reading(row.family, row.subject)).shared
        )
    }

    @Test(
        "the row of a taken-off All profiles takes it back",
        arguments: owning
    )
    func untickReverts(_ row: Row) throws {
        let model = try equalModel(row)
        model.setAllProfiles(row.family, row.subject, false)
        let listed = try #require(
            SettingsDiffRowSource.rows(for: model).first
        )
        #expect(model.canRevert(listed))
        model.revert(listed)
        #expect(!model.isDirty)
    }

    /// A copy is made of the page, its ticks included (#4448).
    @Test("a copy of an unticked page owns the value", arguments: owning)
    func untickIsCopied(_ row: Row) throws {
        let model = try equalModel(row)
        model.selectEditTarget("Home")
        model.setAllProfiles(row.family, row.subject, false)
        for name in ["Work", "Away"] {
            model.setProfile(row.family, row.subject, name, false)
        }
        #expect(!model.copyWaitsOnReach)
        model.saveEditedProfileCopy(named: "Copy")
        #expect(model.editingProfile == "Copy")
        let copy = try #require(model.reading(row.family, row.subject))
        #expect(!copy.shared)
        #expect(copy.users == ["Copy"])
        // The page it was made of is as it was.
        #expect(copy.ownIsShared == ["Work", "Home", "Away"])
    }

    private func mailModel(
        base: SpaceID,
        work: SpaceID? = nil,
        home: SpaceID? = nil,
        away: SpaceID? = nil
    ) throws -> SettingsModel {
        func own(_ space: SpaceID?) -> AppRuleOverride? {
            space.map { AppRuleOverride(rules: [Self.mail: $0]) }
        }
        return try model(
            base: { $0.appRules = [Self.mail: base] },
            work: { $0.appRules = own(work) },
            others: {
                $0.appRules = own($0.name == "Home" ? home : away)
            }
        )
    }

    /// Each profile keeps a value of its own that now equals the shared
    /// one, so the pill does not say All profiles.
    @Test("own values edited to the shared one read as their owners'")
    func ownersAreNoAllProfiles() throws {
        let model = try mailModel(base: "2", work: "1", home: "1", away: "1")
        model.config.appRules[Self.mail] = "2"
        let reached = model.reachDiffRows().compactMap(\.reach)
        #expect(reached.count == 1)
        #expect(reached.first != RuleReachWords.allProfiles)
    }

    /// Home is ticked into Work's list while it follows an equal value.
    @Test("a profile that changed ground beside an edit is listed")
    func groundBesideAnEdit() throws {
        let model = try mailModel(base: "2", work: "1")
        model.config.appRules[Self.mail] = "2"
        model.setReach(.space, Self.mail, .listed(["Work", "Home"]))
        let rows = model.reachDiffRows()
        #expect(rows.count == 1, "\(rows.map(\.label))")
        #expect(rows.first?.oldValue == RuleReachWords.allProfiles)
    }

    /// Away gives up a value equal to the shared one while Home's moves.
    @Test("a profile that changed ground beside a moved one is listed")
    func groundBesideAMovedValue() throws {
        let model = try mailModel(base: "1", home: "2", away: "1")
        for name in ["Home", "Away"] {
            model.setProfile(.space, Self.mail, name, true)
        }
        let rows = model.reachDiffRows()
        #expect(rows.count == 2, "\(rows.map(\.label))")
        #expect(rows.first?.label.contains("Home") == true)
        #expect(rows.last?.label.contains("Away") == true)
        #expect(rows.last?.newValue == RuleReachWords.allProfiles)
    }

    /// A moved rule can join one profile and pass another by.
    @Test("profiles that changed ground opposite ways get a row each")
    func oppositeGrounds() throws {
        func values(own: String) -> ReachValues<SpaceID> {
            ReachValues(
                RuleReachTable(
                    base: [Self.mail: "1"],
                    entries: [own: [Self.mail: "1"]],
                    profiles: ["Work", "Home", "Away"]
                )
            )
        }
        let rows = try mailModel(base: "1").reachRows(
            .appRules(.appRules),
            .space,
            values(own: "Away"),
            values(own: "Home"),
            editing: "Work"
        ) { $0.raw }
        #expect(Set(rows.map(\.id)).count == 2)
        let joined = rows.first { $0.label.contains("Away") }
        #expect(joined?.newValue == RuleReachWords.allProfiles)
        let passed = rows.first { $0.label.contains("Home") }
        #expect(passed?.oldValue == RuleReachWords.allProfiles)
    }

    @Test("an equal own value is no different one")
    func equalOwnIsNotWarned() throws {
        let model = try mailModel(base: "1", home: "1", away: "2")
        func row() throws -> RuleReachReading {
            try #require(model.reading(.space, Self.mail))
        }
        #expect(try row().own.keys.sorted() == ["Away", "Home"])
        #expect(try row().differing == ["Away"])
        // Once the shared one moves, Home no longer has it.
        model.config.appRules[Self.mail] = "2"
        #expect(try row().differing == ["Home"])
    }

    /// The switch writes a value where the page had none, which a page
    /// that follows does not own.
    @Test("a tiling switch turned on and back is no own value in a copy")
    func switchPutBackFollows() throws {
        let model = try model()
        model.selectEditTarget("Home")
        model.config.settings.tiling.offHidesBars = false
        model.config.settings.tiling.start = true
        #expect(!model.copyWaitsOnReach)
        model.saveEditedProfileCopy(named: "Copy")
        let copy = try model.core.profiles.read(name: "Copy")
        #expect(copy.settings.tiling.offHidesBars == nil)
        #expect(copy.settings.tiling.start == nil)
    }

    /// A value edited on a row that follows is the copy's own, the
    /// shared one left alone (#3785).
    @Test("a tiling value edited for everyone is the copy's own")
    func editedSharedToggleIsCopied() throws {
        let model = try model()
        model.selectEditTarget("Home")
        model.config.settings.tiling.start = false
        model.saveEditedProfileCopy(named: "Copy")
        let copy = try model.core.profiles.read(name: "Copy")
        #expect(copy.settings.tiling.start == false)
    }
}
