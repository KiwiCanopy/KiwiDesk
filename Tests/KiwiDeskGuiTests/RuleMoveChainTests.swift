import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Random chains of renames, trashes, ticks and new rules, against a
/// model that gives every row an identity of its own (#4419).
@Suite("chains of rule edits, against a model", .serialized)
@MainActor
struct RuleMoveChainTests {
    private typealias Fixture = RuleMoveReachTests
    private typealias Own = [String: SpaceID?]

    private struct Generator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    /// One page row: the stored rule it is, nil for a new one.
    private struct Row {
        var stored: String?
        var key: String
        var value: SpaceID
        var reach: RuleReach
        var isPicked = false
    }

    private struct Desk {
        var base: [String: SpaceID]
        var own: [String: Own]
        var rows: [Row] = []
        /// Each stored rule trashed: the profiles it was trashed for,
        /// nil for every one that has its value.
        var gone: [String: Set<String>?] = [:]
        var log: [String] = []

        func held(_ key: String, _ name: String) -> SpaceID? {
            if let entry = own[name]?[key] { return entry }
            return base[key]
        }

        func passes(_ key: String, _ name: String) -> Bool {
            guard let entry = own[name]?[key] else { return false }
            return entry == nil || entry != base[key]
        }
    }

    private static let names = ["Work", "Home", "Travel"]
    private static let fragments = ["A", "B", "C", "D", "E"]

    private static func row(_ fragment: String) -> SpaceRuleRow {
        SpaceRuleRow(app: Fixture.app, fragment: fragment)
    }

    /// Values differ by key, so equal ones never read as one rule.
    private func desk(_ random: inout Generator) -> Desk {
        var desk = Desk(base: [:], own: [:])
        for (at, fragment) in Self.fragments.prefix(3).enumerated() {
            let key = Self.row(fragment).key
            let isShared = Int.random(in: 0..<4, using: &random) > 0
            if isShared { desk.base[key] = SpaceID("\(at)0") }
            for (index, name) in Self.names.enumerated() {
                switch Int.random(in: 0..<5, using: &random) {
                case 0:
                    desk.own[name, default: [:]][key] =
                        SpaceID("\(at)\(index + 1)")
                case 1 where isShared:
                    desk.own[name, default: [:]]
                        .updateValue(nil, forKey: key)
                default: break
                }
            }
            guard let value = desk.held(key, "Work") else { continue }
            let follows = desk.own["Work"]?[key] == nil
            desk.rows.append(
                Row(
                    stored: key,
                    key: key,
                    value: value,
                    reach: follows ? .shared(joining: []) : .listed(["Work"])
                )
            )
        }
        return desk
    }

    private func reach(_ random: inout Generator) -> RuleReach {
        let others = Set(
            ["Home", "Travel"].filter { _ in Bool.random(using: &random) }
        )
        return Bool.random(using: &random)
            ? .shared(joining: others) : .listed(others.union(["Work"]))
    }

    // MARK: - The model's answer

    private func written(_ row: Row, _ desk: Desk) -> Set<String> {
        guard let stored = row.stored else { return [] }
        switch row.reach {
        case .listed(let members): return members
        case .shared(let joining):
            return Set(
                Self.names.filter {
                    $0 == "Work" || joining.contains($0)
                        || !desk.passes(stored, $0)
                }
            )
        }
    }

    private func expected(_ desk: Desk) -> [String: [String: SpaceID]] {
        var base = desk.base
        var own = desk.own
        func lose(_ key: String, _ name: String) {
            guard (own[name]?[key]).map({ $0 != nil }) ?? (base[key] != nil)
            else { return }
            if base[key] == nil {
                own[name]?[key] = nil
            } else {
                own[name, default: [:]].updateValue(nil, forKey: key)
            }
        }
        func dropBase(_ key: String) {
            base[key] = nil
            for name in Self.names where own[name]?[key] == .some(nil) {
                own[name]?.removeValue(forKey: key)
            }
        }
        for (key, names) in desk.gone {
            let value = desk.held(key, "Work")
            if names == nil, base[key] == value { dropBase(key) }
            for name in names ?? Set(Self.names)
            where desk.held(key, name) == value { lose(key, name) }
        }
        let moved = desk.rows.filter {
            $0.stored != nil && $0.stored != $0.key
        }
        for row in moved {
            guard let key = row.stored else { continue }
            let losing = written(row, desk)
            if row.reach.isShared || losing.count == 3 { dropBase(key) }
            for name in losing { lose(key, name) }
        }
        let before = base
        let left = own
        func has(_ key: String, _ name: String) -> SpaceID? {
            if let entry = left[name]?[key] { return entry }
            return before[key]
        }
        var result: [String: [String: SpaceID]] = [:]
        for name in Self.names {
            for key in Set(desk.rows.map(\.key)).union(
                Self.fragments.map { Self.row($0).key }
            ) {
                result[name, default: [:]][key] = has(key, name)
            }
        }
        for row in desk.rows
        where row.isPicked || row.stored != row.key {
            var reach = row.reach
            // A new rule nobody picked for starts here alone while
            // another profile still has one on its key.
            if row.stored == nil, !row.isPicked {
                let taken = Self.names.contains { has(row.key, $0) != nil }
                reach = taken ? .listed(["Work"]) : .shared(joining: [])
            }
            for name in Self.names {
                let gets: Bool
                switch reach {
                case .listed(let members): gets = members.contains(name)
                case .shared(let joining):
                    let entry = left[name]?[row.key]
                    let keeps =
                        entry.map { $0 == nil || $0 != before[row.key] }
                        ?? false
                    let isPassed =
                        row.stored != nil && row.stored != row.key
                        && !written(row, desk).contains(name)
                    gets =
                        name == "Work"
                        || joining.contains(name) || !(keeps || isPassed)
                }
                if gets { result[name]?[row.key] = row.value }
            }
        }
        return result
    }

    // MARK: - The edits

    private func edit(
        _ desk: inout Desk,
        _ model: SettingsModel,
        _ random: inout Generator
    ) {
        let free = Self.fragments.filter { fragment in
            !desk.rows.contains { $0.key == Self.row(fragment).key }
        }
        let at = desk.rows.indices.randomElement(using: &random)
        switch Int.random(in: 0..<7, using: &random) {
        case 0, 1, 2:
            guard let at, let to = free.randomElement(using: &random),
                let from = Self.fragments.first(where: {
                    Self.row($0).key == desk.rows[at].key
                })
            else { return }
            desk.log.append("move \(from) to \(to)")
            // The page's reading settles a new row's reach at a move.
            if desk.rows[at].stored == nil, !desk.rows[at].isPicked {
                desk.rows[at].reach =
                    model.titledSpaceReach(desk.rows[at].key)?.shared == true
                    ? .shared(joining: []) : .listed(["Work"])
                desk.rows[at].isPicked = true
            }
            model.moveSpaceRule(from: Self.row(from), to: Self.row(to)) {
                SpaceRuleEdit.setFragment(to, of: Self.row(from), in: &$0)
            }
            desk.rows[at].key = Self.row(to).key
        case 3, 4:
            guard let at else { return }
            let pick = reach(&random)
            desk.log.append("tick \(desk.rows[at].key) \(pick)")
            desk.rows[at].reach = pick
            desk.rows[at].isPicked = true
            model.setReach(.titledSpace, desk.rows[at].key, pick)
        case 5:
            guard let at else { return }
            let row = desk.rows.remove(at: at)
            let isHere = Bool.random(using: &random)
            desk.log.append("trash \(row.key) here \(isHere)")
            if let stored = row.stored {
                if isHere {
                    desk.gone[stored] = .some(["Work"])
                } else if case .listed(let members) = row.reach,
                    members.count < 3
                {
                    desk.gone[stored] = .some(members)
                } else {
                    desk.gone[stored] = .some(nil)
                }
            }
            let page = Self.fragments.map(Self.row).first {
                $0.key == row.key
            }
            guard let page else { return }
            model.removeSpaceRule(page, isHere ? .here : .everywhere)
        default:
            // Only on a key no stored rule was trashed from: that one
            // reads as an edit of it.
            let open = free.filter { desk.gone[Self.row($0).key] == nil }
            guard let to = open.randomElement(using: &random),
                desk.base[Self.row(to).key] == nil
                    || desk.rows.contains(where: {
                        $0.stored == Self.row(to).key
                    })
            else { return }
            let value = SpaceID("\(90 + desk.log.count)")
            desk.log.append("add \(to)")
            desk.rows.append(
                Row(
                    stored: nil,
                    key: Self.row(to).key,
                    value: value,
                    reach: .shared(joining: [])
                )
            )
            model.config.titledAppRules[Self.row(to).key] = value
        }
    }

    @Test("every profile ends as the model says")
    func chains() throws {
        let model = try Fixture.makeModel()
        let opened = try #require(model.ruleReachStored)
        var random = Generator(state: 4419)
        var moved = 0
        for _ in 0..<1500 {
            var desk = desk(&random)
            var stored = opened
            stored.titledAppRules = .titledAppRules(
                base: desk.base,
                overrides: Self.names.map {
                    ($0, AppRuleOverride(rules: desk.own[$0] ?? [:]))
                }
            )
            let start = desk
            model.reachEdits = RuleReachEdits()
            model.ruleReachStored = stored
            model.config.titledAppRules = stored.titledAppRules
                .resolved(for: "Work")
            for _ in 0..<Int.random(in: 1...6, using: &random) {
                edit(&desk, model, &random)
            }
            moved += desk.log.count
            let table = try #require(model.encodedReach?.titledAppRules)
            let wanted = expected(desk)
            for name in Self.names {
                let found = table.resolved(for: name)
                guard found != wanted[name] ?? [:] else { continue }
                Issue.record(
                    """
                    \(name): \(found), not \(wanted[name] ?? [:])
                    \(start.base) \(start.own)
                    \(desk.log.joined(separator: "; "))
                    """
                )
                return
            }
        }
        #expect(moved > 3000)
    }

    @Test("a rename and back leaves the draft clean", arguments: [0, 1])
    func thereAndBack(_ page: Int) throws {
        let model = try Fixture.makeModel(editing: page == 0 ? nil : "Work")
        let opened = try #require(model.ruleReachStored)
        let (a, b) = (Self.row("A"), Self.row("B"))
        // Travel's own rule on the other key has the same value.
        var stored = opened
        stored.titledAppRules = .titledAppRules(
            base: [:],
            overrides: [
                ("Work", AppRuleOverride(rules: [a.key: "1"])),
                ("Home", nil),
                ("Travel", AppRuleOverride(rules: [b.key: "1"])),
            ]
        )
        model.ruleReachStored = stored
        model.config.titledAppRules = [a.key: "1"]
        let clean = model.encodedReach
        for (from, to) in [(a, b), (b, a)] {
            model.moveSpaceRule(from: from, to: to) {
                SpaceRuleEdit.setFragment(to.fragment ?? "", of: from, in: &$0)
            }
            #expect(
                model.encodedReach?.titledAppRules.resolved(for: "Travel")
                    == [b.key: "1"]
            )
        }
        #expect(model.reachEdits == RuleReachEdits())
        #expect(model.encodedReach == clean)
    }
}
