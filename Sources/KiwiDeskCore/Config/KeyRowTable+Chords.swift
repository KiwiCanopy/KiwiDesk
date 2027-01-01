import Foundation

/// A chord of one layer, however a row spells it (#4396).
struct KeyRowPlace: Hashable {
    private let layer: String
    private let chord: KeyCombo?
    /// Text that is no chord stands for itself.
    private let text: String

    /// Nil for a row without a key.
    init?(_ row: KeyRow) {
        guard !row.binding.combo.isEmpty else { return nil }
        layer = row.layer
        chord = KeyCombo.parse(row.binding.combo)
        text = chord == nil ? row.binding.combo : ""
    }
}

extension KeyRow {
    /// Whether both sit on one chord of one layer, in any spelling.
    func sharesChord(with other: KeyRow) -> Bool {
        layer == other.layer && !binding.combo.isEmpty
            && !other.binding.combo.isEmpty
            && (binding.combo == other.binding.combo
                || KeyCombo.equivalent(
                    binding.combo,
                    other.binding.combo
                ))
    }
}

extension KeyPageEdit {
    /// Puts each own row on the chord of a shared one an edit moved into
    /// that one's spelling: a file covers a shared row by its text alone,
    /// and would run both.
    mutating func settleCovered() {
        var spelled: [KeyRowPlace: String] = [:]
        for row in table.shared where moved.contains(row.id) {
            guard let place = KeyRowPlace(row) else { continue }
            spelled[place] = row.binding.combo
        }
        guard !spelled.isEmpty else { return }
        for profile in table.profiles where profile != editing {
            table.own[profile] = table.own[profile]?.map { row in
                guard let combo = KeyRowPlace(row).flatMap({ spelled[$0] })
                else { return row }
                var row = row
                row.binding.combo = combo
                return row
            }
        }
    }
}

extension KeyPageDraft {
    /// This page with each row it edits or reaches further with on the
    /// spelling the files have for its chord: a file answers a shared
    /// row, and leaves one out, by that text (#4396). A row nobody
    /// touched keeps its own, or opening a page would write files.
    func spellingChords(as table: KeyRowTable) -> KeyPageDraft {
        let was = opened.flatMap(\.bindings)
            .reduce(into: [UUID: String]()) { $0[$1.id] = $1.combo }
        func isTouched(_ row: KeyBinding) -> Bool {
            !row.combo.isEmpty
                && (was[row.id] != row.combo || picks[row.id] != nil)
        }
        guard layers.flatMap(\.bindings).contains(where: isTouched)
        else { return self }
        var spelled: [KeyRowPlace: String] = [:]
        // The shared spelling first, then this profile's own.
        let others = table.profiles.filter { $0 != profile }
        let own = ([profile] + others).flatMap { table.own[$0] ?? [] }
        for row in table.shared + own {
            guard let place = KeyRowPlace(row) else { continue }
            spelled[place] = spelled[place] ?? row.binding.combo
        }
        var page = self
        for at in page.layers.indices {
            let layer = page.layers[at].name
            page.layers[at].bindings = page.layers[at].bindings.map {
                let row = KeyRow(layer: layer, binding: $0)
                guard isTouched($0), let place = KeyRowPlace(row),
                    let combo = spelled[place]
                else { return $0 }
                var binding = $0
                binding.combo = combo
                return binding
            }
        }
        return page
    }
}
