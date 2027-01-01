import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Every way three profiles can hold a rule, crossed with every tick,
/// against the ruling of #4419 written out a second time.
@Suite("a moved rule, against the ruling", .serialized)
@MainActor
struct RuleMoveOracleTests {
    private typealias Fixture = RuleMoveReachTests
    private typealias Own = [String: SpaceID?]

    private struct Case {
        var base: [String: SpaceID]
        var own: [String: Own]
        var pick: RuleReach?

        func held(_ key: String, _ name: String) -> SpaceID? {
            if let entry = own[name]?[key] { return entry }
            return base[key]
        }

        /// Whether `name` has an entry of its own that a shared rule
        /// passes by: an equal one too (#4448).
        func passes(_ key: String, _ name: String) -> Bool {
            own[name]?[key] != nil
        }
    }

    private let old = Fixture.work.key
    private let new = Fixture.job.key
    private let names = ["Work", "Home", "Travel"]

    private var cases: [Case] {
        let others: [Own] = [
            [:], [old: "1"], [old: "9"], [old: nil],
            [new: "8"], [old: nil, new: "8"],
        ]
        let subsets: [Set<String>] = [
            [], ["Home"], ["Travel"], ["Home", "Travel"],
        ]
        var picks: [RuleReach?] = [nil]
        picks += subsets.map { .listed($0.union(["Work"])) }
        picks += subsets.map { .shared(joining: $0) }
        var result: [Case] = []
        for (base, work): ([String: SpaceID], Own) in [
            ([old: "1"], [:]), ([old: "1"], [old: "2"]), ([:], [old: "1"]),
            ([old: "1", new: "7"], [new: nil]),
        ] {
            for home in others {
                for travel in others {
                    let own = ["Work": work, "Home": home, "Travel": travel]
                    // A left-out mark needs a shared rule to leave out.
                    if base.isEmpty,
                        own.values.contains(where: { $0[old] == .some(nil) })
                    {
                        continue
                    }
                    for pick in picks {
                        result.append(Case(base: base, own: own, pick: pick))
                    }
                }
            }
        }
        return result
    }

    /// The profiles the row is written in.
    private func written(_ c: Case) -> Set<String> {
        let value = c.held(old, "Work")
        switch c.pick {
        case .listed(let members)?: return members
        case .shared(let joining)?:
            return Set(
                names.filter {
                    $0 == "Work" || joining.contains($0) || !c.passes(old, $0)
                }
            )
        case nil where c.own["Work"]?[old] == nil:
            return Set(names.filter { !c.passes(old, $0) })
        case nil:
            return Set(
                names.filter { c.passes(old, $0) && c.held(old, $0) == value }
            )
        }
    }

    private func expected(_ c: Case, _ name: String) -> [String: SpaceID] {
        var result = c.base
        for (key, value) in c.own[name] ?? [:] { result[key] = value }
        guard written(c).contains(name) else { return result }
        result[old] = nil
        let isShared: Bool
        let isJoined: Bool
        switch c.pick {
        case .shared(let joining)?:
            (isShared, isJoined) = (true, joining.contains(name))
        case .listed?: (isShared, isJoined) = (false, true)
        case nil: (isShared, isJoined) = (c.own["Work"]?[old] == nil, false)
        }
        // A shared rule never overwrites a profile's own one.
        if isShared, !isJoined, name != "Work", c.passes(new, name) {
            return result
        }
        result[new] = c.held(old, "Work")
        return result
    }

    @Test("every profile ends as the ruling says", arguments: [true, false])
    func everyCase(_ ticksFirst: Bool) throws {
        let model = try Fixture.makeModel()
        // As in `RuleMoveChainTests`: nothing here reads the count.
        model.suppressDirty = true
        let opened = try #require(model.ruleReachStored)
        #expect(cases.count > 1000)
        for c in cases {
            var stored = opened
            stored.titledAppRules = .titledAppRules(
                base: c.base,
                overrides: names.map {
                    ($0, AppRuleOverride(rules: c.own[$0] ?? [:]))
                }
            )
            model.reachEdits = RuleReachEdits()
            model.ruleReachStored = stored
            model.config.titledAppRules = stored.titledAppRules
                .resolved(for: "Work")
            if ticksFirst, let pick = c.pick {
                model.reachEdits.reach[.titledSpace] = [
                    old: ReachPick(reach: pick)
                ]
            }
            model.moveSpaceRule(from: Fixture.work, to: Fixture.job) {
                SpaceRuleEdit.setFragment("Job", of: Fixture.work, in: &$0)
            }
            if !ticksFirst, let pick = c.pick {
                model.reachEdits.reach[.titledSpace] = [
                    new: ReachPick(reach: pick)
                ]
            }
            let table = try #require(model.encodedReach?.titledAppRules)
            for name in names {
                let found = table.resolved(for: name)
                let wanted = expected(c, name)
                if found != wanted {
                    Issue.record("\(name): \(found), not \(wanted) in \(c)")
                    return
                }
            }
        }
    }
}
