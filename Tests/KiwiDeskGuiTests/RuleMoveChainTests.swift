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

    /// What the files hold once every rule that went or moved is out.
    private func released(
        _ desk: Desk
    ) -> (base: [String: SpaceID], own: [String: Own]) {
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
        return (base, own)
    }

    /// A new rule nobody picked for starts on Work alone where the key
    /// was a rule of Work's that another profile still has.
    private func startingReach(_ row: Row, _ desk: Desk) -> RuleReach {
        let (base, own) = released(desk)
        let isLeft = Self.names.contains { name in
            (own[name]?[row.key] ?? base[row.key]) != nil
        }
        return isLeft && desk.held(row.key, "Work") != nil
            ? .listed(["Work"]) : .shared(joining: [])
    }

    private func expected(_ desk: Desk) -> [String: [String: SpaceID]] {
        let (before, left) = released(desk)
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
            if row.stored == nil, !row.isPicked {
                reach = startingReach(row, desk)
            }
            for name in Self.names {
                let gets: Bool
                switch reach {
                case .listed(let members): gets = members.contains(name)
                case .shared(let joining):
                    // Left out by the user, or an own rule that stays.
                    let isOut =
                        desk.own[name]?[row.key] == .some(nil)
                        && left[name]?[row.key] == .some(nil)
                    let own = (left[name]?[row.key] ?? nil)
                    let keeps =
                        isOut || own != nil && own != before[row.key]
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
                desk.rows[at].reach = startingReach(desk.rows[at], desk)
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
            // Not on a shared rule Work leaves out: that one is edited.
            let open = free.filter { fragment in
                let key = Self.row(fragment).key
                return desk.base[key] == nil || desk.held(key, "Work") != nil
            }
            guard let to = open.randomElement(using: &random) else { return }
            let key = Self.row(to).key
            // A trashed rule added back as it was is that rule again.
            let isAgain = desk.gone[key] != nil && Bool.random(using: &random)
            let value =
                (isAgain ? desk.held(key, "Work") : nil)
                ?? SpaceID("\(90 + desk.log.count)")
            desk.log.append("add \(to) again \(isAgain)")
            if isAgain { desk.gone[key] = nil }
            let follows = desk.own["Work"]?[key] == nil
            desk.rows.append(
                Row(
                    stored: isAgain ? key : nil,
                    key: Self.row(to).key,
                    value: value,
                    reach: isAgain && !follows
                        ? .listed(["Work"]) : .shared(joining: [])
                )
            )
            model.config.titledAppRules[Self.row(to).key] = value
        }
    }

    @Test("every profile ends as the model says")
    func chains() throws {
        let model = try Fixture.makeModel()
        // Every write would count the draft's changes, which no check
        // here reads and most of the time went to (#4478).
        model.suppressDirty = true
        let opened = try #require(model.ruleReachStored)
        var random = Generator(state: 4419)
        var moved = 0
        var wrong = 0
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
                wrong += 1
                if wrong == 6 { return }
            }
        }
        #expect(moved > 3000)
    }
}
