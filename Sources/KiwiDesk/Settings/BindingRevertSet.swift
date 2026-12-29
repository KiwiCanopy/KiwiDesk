import Foundation
import KiwiDeskCore

/// Which bindings one shortcut row's ↺ takes back (#2412): the
/// pressed binding and every other changed binding of its layer
/// that its chords moved to or from, read from who holds each chord
/// now; never another layer's or an unchanged binding. The ↺ and
/// its words both read it. `layer` is the draft's name and `saved`
/// the name the baseline holds the layer under, which a rename
/// makes differ.
enum BindingRevertSet {
    /// The actions (`KeyBinding.lua`) the ↺ on `lua` takes back,
    /// `lua` first.
    static func walk(
        layer: String,
        saved: String,
        lua: String,
        draft: [KeyLayer],
        baseline: [KeyLayer]
    ) -> [String] {
        let now = rows(layer, in: draft)
        let was = rows(saved, in: baseline)
        func chords(_ action: String, _ rows: [KeyBinding]) -> Set<String> {
            Set(rows.filter { $0.lua == action }.map(\.combo))
                .subtracting([""])
        }
        func ids(_ action: String, _ rows: [KeyBinding]) -> Set<UUID> {
            Set(rows.filter { $0.lua == action }.map(\.id))
        }
        let candidates = Set((now + was).map(\.lua)).filter {
            changed($0, now, was)
        }
        var set = [lua]
        var index = 0
        while index < set.count {
            let action = set[index]
            index += 1
            let back = was.filter { $0.lua == action }
            let wants = chords(action, was).union(
                returning(layer, saved, draft, baseline, on: back)
            )
            let holds = chords(action, now)
            for other in candidates.sorted() where !set.contains(other) {
                let took = !wants.isDisjoint(with: chords(other, now))
                let lost = !holds.isDisjoint(with: chords(other, was))
                // A row whose action the draft changed is both's.
                let turned = !ids(action, was).isDisjoint(
                    with: ids(other, now)
                )
                if took || lost || turned { set.append(other) }
            }
        }
        return set
    }

    /// `draft` with `actions` of `layer` put back as `baseline`
    /// holds them under `saved`, each at its saved place; a draft
    /// row running the same action (`NavigationChords.sameAction`)
    /// goes too, so no action keeps a second chord, and so does a
    /// saved row the draft gave another action, so no id is on two. A
    /// key sequence on a chord that comes back goes, a saved one to the
    /// chord it had (#4421).
    static func restore(
        _ actions: [String],
        layer: String,
        saved: String,
        draft: [KeyLayer],
        baseline: [KeyLayer]
    ) -> [KeyLayer] {
        guard let at = draft.firstIndex(where: { $0.name == layer }) else {
            return draft
        }
        let taken = Set(actions)
        let back = rows(saved, in: baseline).enumerated().filter {
            taken.contains($0.element.lua)
        }
        var layers = draft
        let savedLeaders =
            baseline.first { $0.name == saved }?.sequences ?? []
        let leaders = sequences(
            in: draft[at],
            on: back.map(\.element),
            saved: savedLeaders
        )
        var bindings = layers[at].bindings.compactMap { row in
            guard leaders.contains(row.id) else { return row }
            return savedLeaders.first { $0.id == row.id }
        }.filter { row in
            !taken.contains(row.lua)
                && !back.contains {
                    row.id == $0.element.id
                        || NavigationChords.sameAction(row, $0.element)
                }
        }
        for (place, row) in back {
            bindings.insert(row, at: min(place, bindings.count))
        }
        layers[at].bindings = bindings
        return layers
    }

    /// `draft` with `lua`'s saved rows back in every layer whose
    /// saved copy holds them, each with its clash set — a lens's
    /// toggle or a layer's switch rows — and the ids of every row it
    /// took or put back, whose picks go with them. `saved` names a
    /// draft layer's saved name.
    static func restoreEverywhere(
        _ lua: String,
        draft: [KeyLayer],
        baseline: [KeyLayer],
        saved: (String) -> String
    ) -> (layers: [KeyLayer], rows: [UUID]) {
        var layers = draft
        var ids: [UUID] = []
        for layer in draft.map(\.name) {
            let name = saved(layer)
            guard rows(name, in: baseline).contains(where: { $0.lua == lua })
            else { continue }
            let set = walk(
                layer: layer,
                saved: name,
                lua: lua,
                draft: layers,
                baseline: baseline
            )
            ids += rowIDs(
                set,
                layer: layer,
                saved: name,
                draft: layers,
                baseline: baseline
            )
            layers = restore(
                set,
                layer: layer,
                saved: name,
                draft: layers,
                baseline: baseline
            )
        }
        return (layers, ids)
    }

    /// The rows of `actions`, in the draft and as saved, and each
    /// sequence the draft added that gives way to one.
    static func rowIDs(
        _ actions: [String],
        layer: String,
        saved: String,
        draft: [KeyLayer],
        baseline: [KeyLayer]
    ) -> [UUID] {
        let now = rows(layer, in: draft)
        let was = rows(saved, in: baseline).filter {
            actions.contains($0.lua)
        }
        let kept = baseline.first { $0.name == saved }?.sequences ?? []
        let added = draft.first { $0.name == layer }.map {
            sequences(in: $0, on: was, saved: kept).filter { id in
                !kept.contains { $0.id == id }
            }
        }
        return now.filter { actions.contains($0.lua) }.map(\.id)
            + was.map(\.id) + (added ?? [])
    }

    /// The key sequences of `layer` whose leader a row of `back` is
    /// on, or one of the `saved` sequences that returns for it.
    private static func sequences(
        in layer: KeyLayer,
        on back: [KeyBinding],
        saved: [KeyBinding]
    ) -> [UUID] {
        var back = back
        var found: [UUID] = []
        var index = 0
        while index < back.count {
            let combo = back[index].combo
            index += 1
            guard !combo.isEmpty else { continue }
            for row in layer.sequences
            where !found.contains(row.id)
                && KeyCombo.equivalent(combo, row.combo)
            {
                found.append(row.id)
                back += saved.filter { $0.id == row.id }
            }
        }
        return found
    }

    /// The saved chords of the sequences that go back when `back` does.
    private static func returning(
        _ layer: String,
        _ saved: String,
        _ draft: [KeyLayer],
        _ baseline: [KeyLayer],
        on back: [KeyBinding]
    ) -> [String] {
        guard let page = draft.first(where: { $0.name == layer }) else {
            return []
        }
        let was = baseline.first { $0.name == saved }?.sequences ?? []
        let leaders = sequences(in: page, on: back, saved: was)
        return
            was.filter { leaders.contains($0.id) }.map(\.combo)
    }

    private static func rows(
        _ layer: String,
        in layers: [KeyLayer]
    ) -> [KeyBinding] {
        // A key sequence's Lua is empty, so it is no action a ↺
        // walks; a sequence edit has no ↺ of its own (#1871, #3124).
        layers.first { $0.name == layer }?.pressBindings ?? []
    }

    /// Whether the draft holds `lua`'s rows otherwise than saved.
    private static func changed(
        _ lua: String,
        _ now: [KeyBinding],
        _ saved: [KeyBinding]
    ) -> Bool {
        let mine = { (rows: [KeyBinding]) in
            rows.filter { $0.lua == lua }.map(\.combo).sorted()
        }
        return mine(now) != mine(saved)
    }
}
