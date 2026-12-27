import Foundation
import Testing

@testable import KiwiDeskCore

/// Every kind of edit of a page of shortcuts against an independent
/// model of what each profile then runs (#4312). A case prints its
/// start and its edits, so one can be run by hand.
@Suite("Every shortcut edit against a model (#4312)")
struct KeyReachModelTests {
    typealias Oracle = KeyReachOracle

    private static let chords = ["alt+j", "alt+k", "alt+l", "alt+m"]
    private static let actions = ["a()", "b()", "c()"]

    struct Generator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private static func desk(_ model: Oracle, _ names: [String]) -> KeyDesk {
        let shared = model.shared.sorted { $0.key < $1.key }.map(\.value)
        return KeyDesk(
            base: KeyDesk.layers(shared.map { ($0.chord, $0.action) }),
            overrides: names.map { name in
                let mine = model.profiles[name] ?? Oracle.Profile()
                let over = KeyLayerOverride(
                    layers: mine.own.isEmpty
                        ? []
                        : KeyDesk.layers(
                            mine.own.sorted { $0.key < $1.key }
                                .map { ($0.key, $0.value) }
                        ),
                    removed: [
                        KeyLayer.defaultName: mine.refused.sorted()
                            .compactMap { model.shared[$0]?.chord }
                    ]
                )
                return (name, over.isEmpty ? nil : over)
            }
        )
    }

    /// Saves the edits in both, and compares the base and everyone.
    private static func check(
        _ model: inout Oracle,
        _ desk: inout KeyDesk,
        page name: String,
        isLoaded: Bool,
        _ fates: [Oracle.Row: Oracle.Fate],
        _ added: [Oracle.Added]
    ) -> Bool {
        let start = "\(model.shared) \(model.profiles)"
        let opened = model.rows(name)
        var page = desk.page(name, isLoaded: isLoaded)
        var ids: [Oracle.Row: UUID] = [:]
        for (row, held) in opened {
            ids[row] = page.id(held.action, held.chord)
        }
        for (row, fate) in fates {
            guard let id = ids[row] else {
                Issue.record("no row \(row): \(start)")
                return false
            }
            switch fate {
            case .here: page.drop(id, .here)
            case .everywhere: page.drop(id, .everywhere)
            case .replaced: page.drop(id)
            case .at(let chord, let action, let tick):
                page.edit(id) {
                    $0.combo = chord
                    $0.lua = action
                }
                guard let tick else { continue }
                if case .shared = row {
                    page.picks[id] = .shared(joining: [tick])
                } else {
                    page.picks[id] = .listed([name, tick])
                }
            }
        }
        for row in added {
            page.add(
                KeyBinding(combo: row.chord, lua: row.action),
                to: KeyLayer.defaultName
            )
        }
        let wanted = Set(
            page.layers.flatMap(\.bindings).map { "\($0.combo) \($0.lua)" }
        )
        desk.save(page)
        model.save(name, isLoaded: isLoaded, fates, added)
        var isRight = desk.runs(name) == wanted
        let names = desk.overrides.map { Optional($0.profile) } + [nil]
        for other in names where desk.runs(other) != model.runs(other) {
            isRight = false
        }
        // A file that differs shows only some Saves later.
        for other in names.compactMap(\.self)
        where desk.file(other) != model.file(other) {
            isRight = false
        }
        guard !isRight else { return true }
        let seen = names.map { name in
            let file =
                name.map { "; file \(desk.file($0)), \(model.file($0))" } ?? ""
            return "\(name ?? "base"): \(desk.runs(name).sorted())"
                + " wants \(model.runs(name).sorted())" + file
        }.joined(separator: "\n")
        Issue.record(
            """
            \(start)
            \(name) loaded \(isLoaded): \(fates) + \(added)
            page \(wanted.sorted())
            \(seen)
            """
        )
        return false
    }

    /// Two profiles, two actions, three chords: every start, every
    /// single edit, from either page.
    @Test("every single edit", arguments: ["Work", "Home"], [true, false])
    func everySingleEdit(_ page: String, _ isLoaded: Bool) {
        let chords = Array(Self.chords.prefix(3))
        let actions = Array(Self.actions.prefix(2))
        var ran = 0
        var wrong = 0
        for start in 0..<(27 * 64) where wrong < 5 {
            var model = Oracle(shared: [:], profiles: ["Work": .init()])
            var home = Oracle.Profile()
            var (base, held) = (start % 27, start / 27)
            for (tag, chord) in chords.enumerated() {
                let shared = base % 3
                base /= 3
                if shared > 0 {
                    model.shared[tag] = .init(
                        chord: chord,
                        action: actions[shared - 1]
                    )
                }
                switch held % 4 {
                case 1 where shared > 0: home.refused.insert(tag)
                case 2 where shared != 1: home.own[chord] = actions[0]
                case 3 where shared != 2: home.own[chord] = actions[1]
                default: break
                }
                held /= 4
            }
            model.profiles["Home"] = home
            for (fates, added) in Self.edits(model, page, chords, actions) {
                var after = model
                var desk = Self.desk(model, ["Work", "Home"])
                ran += 1
                if !Self.check(
                    &after,
                    &desk,
                    page: page,
                    isLoaded: isLoaded,
                    fates,
                    added
                ) {
                    wrong += 1
                    if wrong == 5 { break }
                }
            }
        }
        #expect(wrong > 0 || ran > 10_000, "ran \(ran)")
    }

    private static func edits(
        _ model: Oracle,
        _ page: String,
        _ chords: [String],
        _ actions: [String]
    ) -> [(fates: [Oracle.Row: Oracle.Fate], added: [Oracle.Added])] {
        let rows = model.rows(page)
        let kept = rows.mapValues {
            Oracle.Fate.at($0.chord, $0.action, tick: nil)
        }
        let other = page == "Work" ? "Home" : "Work"
        var result: [([Oracle.Row: Oracle.Fate], [Oracle.Added])] = []
        for (row, held) in rows {
            var fates: [Oracle.Fate] = [
                .here, .everywhere, .at(held.chord, held.action, tick: other),
                .at(held.chord, "c()", tick: nil),
            ]
            for chord in chords where chord != held.chord {
                fates.append(.at(chord, held.action, tick: nil))
                fates.append(.at(chord, held.action, tick: other))
            }
            for fate in fates {
                var all = kept
                all[row] = fate
                if case .at(let chord, _, _) = fate {
                    for (rival, at) in rows
                    where rival != row && at.chord == chord {
                        all[rival] = .replaced
                    }
                }
                result.append((all, []))
            }
        }
        for chord in chords
        where !rows.values.contains(where: { $0.chord == chord }) {
            for action in actions
            where !model.shared.values.contains(
                .init(chord: chord, action: action)
            ) {
                result.append((kept, [.init(chord: chord, action: action)]))
            }
        }
        return result
    }

    /// Several rows of a page changed in one Save, Save after Save.
    @Test("several edits in one Save, in chains", arguments: 0..<8)
    func chains(_ part: Int) {
        let names = ["Work", "Home", "Travel"]
        var wrong = 0
        for seed in 0..<400 where wrong < 3 {
            var random = Generator(state: UInt64(part * 10_000 + seed))
            var model = Self.start(names, &random)
            var desk = Self.desk(model, names)
            for _ in 0..<4 {
                let page = names.randomElement(using: &random) ?? "Work"
                let (fates, added) = Self.batch(model, page, names, &random)
                guard
                    Self.check(
                        &model,
                        &desk,
                        page: page,
                        isLoaded: Bool.random(using: &random),
                        fates,
                        added
                    )
                else {
                    wrong += 1
                    break
                }
            }
        }
    }

    private static func start(
        _ names: [String],
        _ random: inout Generator
    ) -> Oracle {
        var model = Oracle(shared: [:], profiles: [:])
        for (tag, chord) in chords.enumerated()
        where Int.random(in: 0..<4, using: &random) > 0 {
            model.shared[tag] = .init(
                chord: chord,
                action: actions.randomElement(using: &random) ?? "a()"
            )
        }
        for name in names {
            var mine = Oracle.Profile()
            for (tag, chord) in chords.enumerated() {
                switch Int.random(in: 0..<5, using: &random) {
                case 0 where model.shared[tag] != nil:
                    mine.refused.insert(tag)
                case 1:
                    let action = actions.randomElement(using: &random) ?? "a()"
                    if model.shared[tag]?.action != action {
                        mine.own[chord] = action
                    }
                default: break
                }
            }
            model.profiles[name] = mine
        }
        return model
    }

    private static func batch(
        _ model: Oracle,
        _ page: String,
        _ names: [String],
        _ random: inout Generator
    ) -> (fates: [Oracle.Row: Oracle.Fate], added: [Oracle.Added]) {
        let rows = model.rows(page).sorted { $0.value.chord < $1.value.chord }
        let others = names.filter { $0 != page }
        var fates: [Oracle.Row: Oracle.Fate] = [:]
        var free = chords.shuffled(using: &random)
        // Edits first: they take a chord from a row left alone.
        var alone: [(Oracle.Row, Oracle.Shared)] = []
        for (row, held) in rows {
            switch Int.random(in: 0..<8, using: &random) {
            case 0: fates[row] = .here
            case 1: fates[row] = .everywhere
            case 2, 3, 4:
                let tick =
                    Int.random(in: 0..<4, using: &random) == 0
                    ? others.randomElement(using: &random) : nil
                let action =
                    Int.random(in: 0..<4, using: &random) == 0
                    ? actions.randomElement(using: &random) ?? held.action
                    : held.action
                fates[row] = .at(free.removeFirst(), action, tick: tick)
            default: alone.append((row, held))
            }
        }
        for (row, held) in alone {
            guard let at = free.firstIndex(of: held.chord) else {
                fates[row] = .replaced
                continue
            }
            free.remove(at: at)
            fates[row] = .at(held.chord, held.action, tick: nil)
        }
        var added: [Oracle.Added] = []
        if let chord = free.first, Bool.random(using: &random),
            let action = actions.randomElement(using: &random)
        {
            // One equal to a stored row is that row again, which the
            // named tests cover.
            let row = Oracle.Shared(chord: chord, action: action)
            if !model.shared.values.contains(row),
                !rows.contains(where: { $0.value == row })
            {
                added.append(.init(chord: chord, action: action))
            }
        }
        return (fates, added)
    }
}
