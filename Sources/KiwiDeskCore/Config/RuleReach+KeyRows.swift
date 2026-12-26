import Foundation

// An action's further rows (#4302). The key table files one value per
// action; a profile can hold more: a second chord, or the shared row
// in its own words. `extras` lists those, so no edit of the filed
// value takes one along or hands it to another profile.

/// One row of a page: its value, and the one it had when the page was
/// opened, nil for a row the draft added.
struct KeyPageRow: Equatable {
    var value: String
    var was: String?
}

/// A page's rows of one action, told apart by the files it was
/// opened from: the one owner of which row stands for a shared one.
struct KeyRowSplit: Equatable {
    /// What the key table files for the page.
    var entry: String?
    /// The rows that stand for the shared ones, `was` the stored one.
    var sharedRows: [KeyPageRow] = []
    /// The values that are the profile's own.
    var own: [String] = []

    var shared: [String] { sharedRows.map(\.value) }

    /// A row stands for the stored one it was opened as. One with no
    /// such record stands for the stored row on its value, then for
    /// one that is gone, a shared one first. One more than the files
    /// held is shared where the page holds a shared row or held none.
    init(page: [KeyPageRow], storedPage: [String], storedBase: [String]) {
        var free = page
        func take(_ found: (KeyPageRow) -> Bool) -> KeyPageRow? {
            free.firstIndex(where: found).map { free.remove(at: $0) }
        }
        var now: [KeyPageRow?] = storedPage.map { stored in
            take { $0.was == stored }
        }
        for at in now.indices where now[at] == nil {
            now[at] = take { $0.value == storedPage[at] }
        }
        let isShared = storedPage.map(storedBase.contains)
        for wanted in [true, false] {
            for at in now.indices
            where now[at] == nil && isShared[at] == wanted && !free.isEmpty {
                now[at] = free.removeFirst()
            }
        }
        for at in now.indices {
            guard let row = now[at] else { continue }
            if isShared[at] {
                sharedRows.append(
                    KeyPageRow(value: row.value, was: storedPage[at])
                )
            } else {
                own.append(row.value)
            }
        }
        let added = free.map { KeyPageRow(value: $0.value) }
        if !storedPage.isEmpty && !isShared.contains(true) {
            own += added.map(\.value)
            entry = now[0]?.value
        } else {
            sharedRows += added
            let first =
                storedPage.firstIndex { $0 == storedBase.first }
                ?? isShared.firstIndex(of: true)
            entry = first.flatMap { now[$0]?.value } ?? shared.first
        }
    }
}

extension RuleReachTable where Value == String {
    /// Every row of each key on a page, in row order. `opened` holds
    /// the page's rows as it was opened, by their id.
    static func pageRows(
        _ page: [KeyLayer],
        opened: [UUID: KeyBinding]
    ) -> [String: [KeyPageRow]] {
        page.flatMap(keyedRows).reduce(into: [:]) { result, held in
            let old = opened[held.row.id]
            let same = !held.row.isSequence && old?.lua == held.row.lua
            result[held.key, default: []].append(
                KeyPageRow(
                    value: value(of: held.row),
                    was: same ? old?.combo : nil
                )
            )
        }
    }

    /// Each key's value as `page` holds it, for the encode: the row
    /// the files' own value stands for, never a further one.
    public static func entries(
        page: [KeyLayer],
        opened: [UUID: KeyBinding],
        storedPage: [KeyLayer],
        storedBase: [KeyLayer]
    ) -> [String: String] {
        let storedPage = allCombos(storedPage)
        let storedBase = allCombos(storedBase)
        return pageRows(page, opened: opened).reduce(into: [:]) {
            $0[$1.key] =
                KeyRowSplit(
                    page: $1.value,
                    storedPage: storedPage[$1.key] ?? [],
                    storedBase: storedBase[$1.key] ?? []
                ).entry
        }
    }

    /// The values `override`'s own rows hold beside `entry`, the
    /// ones the table files for the profile.
    static func extras(
        of override: KeyLayerOverride?,
        entry: [String: String?]
    ) -> [String: [String]] {
        guard let override else { return [:] }
        let live = override.layers.filter {
            !override.leftOut.contains($0.name)
        }
        var result = allCombos(live)
        for (key, value) in entry {
            guard let value,
                let at = result[key]?.firstIndex(of: value)
            else { continue }
            result[key]?.remove(at: at)
        }
        return result.filter { !$0.value.isEmpty }
    }

    /// The values `profile`'s rows of `key` hold once written: its
    /// filed one, or every shared one it follows, then its further
    /// ones still in `desired`.
    func rows(
        _ key: String,
        for profile: String,
        in desired: [KeyLayer],
        newBase: [KeyLayer]
    ) -> [String] {
        var target: [String] = []
        if let entry = entries[profile]?[key] {
            target = entry.map { [$0] } ?? []
        } else if base[key] != nil {
            target = Self.allCombos(newBase)[key] ?? []
        }
        let held = Self.allCombos(desired)[key] ?? []
        for value in extras[profile]?[key] ?? []
        where held.contains(value) && !target.contains(value) {
            target.append(value)
        }
        return target
    }
}

extension Array where Element == KeyLayer {
    /// These shared layers with each row's words taken from the
    /// stored shared row, except words the page changed: a page shows
    /// its profile's own description, which is no shared one.
    /// `moved` names, by key and value, the stored value a row stands
    /// for where it has another.
    func wordedAs(
        _ storedBase: [KeyLayer],
        unlessChangedFrom storedPage: [KeyLayer],
        moved: [String: [String: String]] = [:]
    ) -> [KeyLayer] {
        typealias Table = RuleReachTable<String>
        func rows(_ layers: [KeyLayer], _ name: String)
            -> [String: [KeyBinding]]
        {
            layers.filter { $0.name == name }.flatMap(Table.keyedRows)
                .reduce(into: [:]) { $0[$1.key, default: []].append($1.row) }
        }
        return map { layer in
            let shared = rows(storedBase, layer.name)
            let paged = rows(storedPage, layer.name)
            var layer = layer
            layer.bindings = layer.bindings.map { row in
                guard !row.isSequence,
                    let key = Table.key(of: row, layer: layer.name),
                    let theirs = shared[key]
                else { return row }
                let combo = moved[key]?[row.combo] ?? row.combo
                let same = theirs.first { $0.combo == combo }
                let old = same ?? theirs[0]
                guard
                    let seen = paged[key]?.first(where: {
                        $0.combo == old.combo
                    })
                else {
                    // The page never showed it: the stored row whole.
                    return same?.combo == row.combo ? same ?? row : row
                }
                var row = row
                if row.desc == seen.desc { row.desc = old.desc }
                if row.group == seen.group { row.group = old.group }
                if row.symbol == seen.symbol { row.symbol = old.symbol }
                if row.kind == seen.kind, row.kind == old.kind,
                    row.label == seen.label
                {
                    row.label = old.label
                }
                return row
            }
            return layer
        }
    }

    /// These shared layers with their rows in the stored order: a page
    /// that hides a shared row has it rebuilt at the end. A new row
    /// stays behind the one it follows. `moved` as in `wordedAs`.
    func orderedAs(
        _ storedBase: [KeyLayer],
        moved: [String: [String: String]]
    ) -> [KeyLayer] {
        typealias Table = RuleReachTable<String>
        return map { layer in
            guard let old = storedBase.first(where: { $0.name == layer.name })
            else { return layer }
            var places: [String: Int] = [:]
            for (place, held) in Table.keyedRows(old).enumerated() {
                let id = held.key + "\u{1F}" + Table.value(of: held.row)
                if places[id] == nil { places[id] = place }
            }
            var last = -1
            let ranked = layer.bindings.enumerated().map { at, row in
                if let key = Table.key(of: row, layer: layer.name) {
                    let value = Table.value(of: row)
                    let id = key + "\u{1F}" + (moved[key]?[value] ?? value)
                    last = places[id] ?? last
                }
                return (place: last, at: at, row: row)
            }
            var layer = layer
            layer.bindings =
                ranked.sorted { ($0.place, $0.at) < ($1.place, $1.at) }
                .map(\.row)
            return layer
        }
    }
}
