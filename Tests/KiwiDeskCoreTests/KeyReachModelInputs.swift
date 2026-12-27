import Foundation

@testable import KiwiDeskCore

/// What `KeyReachModelTests` starts from and does: random files, every
/// single edit of a page, and batches of them.
extension KeyReachModelTests {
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

    static func desk(_ model: Oracle, _ names: [String]) -> KeyDesk {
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

    static func edits(
        _ model: Oracle,
        _ page: String,
        _ chords: [String],
        _ actions: [String]
    ) -> [(fates: [Oracle.Row: Oracle.Fate], added: [Oracle.Added])] {
        let rows = model.rows(page)
        let kept = rows.mapValues {
            Oracle.Fate.at($0.chord, $0.action, .standard)
        }
        let other = page == "Work" ? "Home" : "Work"
        var result: [([Oracle.Row: Oracle.Fate], [Oracle.Added])] = []
        for (row, held) in rows {
            var fates: [Oracle.Fate] = [
                .here, .everywhere, .at(held.chord, "c()", .standard),
            ]
            let picks: [Oracle.Reach] = [
                .shared([]), .shared([other]), .listed([]), .listed([other]),
            ]
            for pick in picks {
                fates.append(.at(held.chord, held.action, pick))
                fates.append(.at(held.chord, "c()", pick))
            }
            for chord in chords where chord != held.chord {
                for pick in [.standard] + picks {
                    fates.append(.at(chord, held.action, pick))
                }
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
                let reaches: [Oracle.Reach] = [
                    .standard, .shared([other]), .listed([other]),
                ]
                for reach in reaches {
                    let add = Oracle.Added(
                        chord: chord,
                        action: action,
                        reach: reach
                    )
                    result.append((kept, [add]))
                }
            }
        }
        return result
    }

    static func start(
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
                    // Beside a mark on its chord too: a file can hold
                    // both.
                    let action = actions.randomElement(using: &random) ?? "a()"
                    if model.shared[tag]?.action != action {
                        mine.own[chord] = action
                        if model.shared[tag] != nil,
                            Bool.random(using: &random)
                        {
                            mine.refused.insert(tag)
                        }
                    }
                default: break
                }
            }
            model.profiles[name] = mine
        }
        return model
    }

    /// Mostly none, else either pick with any of the others.
    static func reach(
        _ others: [String],
        _ random: inout Generator
    ) -> Oracle.Reach {
        guard Int.random(in: 0..<3, using: &random) == 0 else {
            return .standard
        }
        let names = Set(others.filter { _ in Bool.random(using: &random) })
        return Bool.random(using: &random) ? .shared(names) : .listed(names)
    }

    static func batch(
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
                let action =
                    Int.random(in: 0..<4, using: &random) == 0
                    ? actions.randomElement(using: &random) ?? held.action
                    : held.action
                fates[row] = .at(
                    free.removeFirst(),
                    action,
                    reach(others, &random)
                )
            default: alone.append((row, held))
            }
        }
        for (row, held) in alone {
            guard let at = free.firstIndex(of: held.chord) else {
                fates[row] = .replaced
                continue
            }
            free.remove(at: at)
            fates[row] = .at(held.chord, held.action, .standard)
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
                added.append(
                    .init(
                        chord: chord,
                        action: action,
                        reach: reach(others, &random)
                    )
                )
            }
        }
        return (fates, added)
    }
}
