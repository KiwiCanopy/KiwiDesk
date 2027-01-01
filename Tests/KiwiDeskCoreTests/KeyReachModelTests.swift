import Foundation
import Testing

@testable import KiwiDeskCore

/// Every kind of edit of a page of shortcuts against an independent
/// model of what each profile then runs (#4312). A case prints its
/// start and its edits, so one can be run by hand. Slow on purpose:
/// it runs every distinct start of three chords against every edit
/// (#4499). No model row is without a key, so a × is
/// `KeyRowCountedTests`' to cover.
@Suite("Every shortcut edit against a model (#4312)")
struct KeyReachModelTests {
    typealias Oracle = KeyReachOracle

    static let chords = ["alt+j", "alt+k", "alt+l", "alt+m"]
    static let actions = ["a()", "b()", "c()"]

    private static func pick(_ reach: Oracle.Reach, _ page: String)
        -> RuleReach?
    {
        switch reach {
        case .standard: nil
        case .shared(let names): .shared(joining: names)
        case .listed(let names): .listed(names.union([page]))
        }
    }

    /// Whether a Save of the page as it then opens writes nothing.
    private static func isSettled(
        _ desk: KeyDesk,
        _ name: String,
        _ isLoaded: Bool
    ) -> Bool {
        var snapshot = desk.snapshot
        snapshot.encodeKeys(desk.page(name, isLoaded: isLoaded))
        return !snapshot.keyBaseMoved && !snapshot.pageMoved
            && !snapshot.keyLayers.profiles.contains {
                snapshot.keyOverrideMoved($0)
            }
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
        // Described only for a report, since this runs for every edit.
        let start = model
        let opened = model.rows(name)
        var page = desk.page(name, isLoaded: isLoaded)
        var ids: [Oracle.Row: UUID] = [:]
        for (row, held) in opened {
            ids[row] = page.id(held.action, held.chord)
        }
        for (row, fate) in fates {
            guard let id = ids[row] else {
                Issue.record(
                    "no row \(row): \(start.shared) \(start.profiles)"
                )
                return false
            }
            switch fate {
            case .here: page.drop(id, .here)
            case .everywhere: page.drop(id, .everywhere)
            case .replaced: page.drop(id)
            case .at(let chord, let action, let reach):
                page.edit(id) {
                    $0.combo = chord
                    $0.lua = action
                }
                page.picks[id] = Self.pick(reach, name)
            }
        }
        for row in added {
            let binding = KeyBinding(combo: row.chord, lua: row.action)
            page.add(binding, to: KeyLayer.defaultName)
            page.picks[binding.id] = Self.pick(row.reach, name)
        }
        // Neither the page's order nor the file's says anything.
        for at in page.layers.indices { page.layers[at].bindings.reverse() }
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
        if !Self.isSettled(desk, name, isLoaded) { isRight = false }
        if !Self.leavesOneKey(
            desk,
            name,
            from: start,
            wanted,
            opened,
            fates,
            added
        ) {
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
            \(start.shared) \(start.profiles)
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
        var starts = 0
        var ran = 0
        var wrong = 0
        for start in 0..<(27 * 64) where wrong < 5 {
            var model = Oracle(shared: [:], profiles: ["Work": .init()])
            var home = Oracle.Profile()
            var (base, held) = (start % 27, start / 27)
            var isRepeat = false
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
                case 0: break
                // No such row: the same start as with 0 here.
                default: isRepeat = true
                }
                held /= 4
            }
            if isRepeat { continue }
            starts += 1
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
        // Three ways to share a chord, each with three for Home, over
        // three chords.
        #expect(wrong > 0 || starts == 9 * 9 * 9)
        #expect(wrong > 0 || ran > 10_000, "ran \(ran)")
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

}
