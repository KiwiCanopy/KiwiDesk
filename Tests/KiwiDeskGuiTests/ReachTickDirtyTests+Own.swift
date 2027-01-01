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
}
