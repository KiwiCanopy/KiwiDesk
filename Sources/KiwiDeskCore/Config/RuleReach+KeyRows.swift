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
    /// The page row's own id, nil once it stands for a stored one.
    var id: UUID?
    /// The key and value it was opened as where that was the
    /// profile's own row of another action, so it stands for no
    /// stored row here (#4312).
    var ownBefore: KeyPageOrigin?
}

/// A stored row a page row was opened as.
struct KeyPageOrigin: Equatable {
    var key: String
    var value: String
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
    /// held is shared where the page holds a shared row or held none —
    /// save the profile's own row of another action, which stays its
    /// own (#4312).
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
            where now[at] == nil && isShared[at] == wanted {
                now[at] = take { $0.ownBefore == nil }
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
        let added = free.filter { $0.ownBefore == nil }
            .map { KeyPageRow(value: $0.value) }
        let moved = free.filter { $0.ownBefore != nil }.map(\.value)
        own += moved
        if !storedPage.isEmpty && !isShared.contains(true) {
            own += added.map(\.value)
            entry = now[0]?.value
        } else {
            sharedRows += added
            let first =
                storedPage.firstIndex { $0 == storedBase.first }
                ?? isShared.firstIndex(of: true)
            entry = first.flatMap { now[$0]?.value } ?? shared.first
            if storedPage.isEmpty, entry == nil { entry = moved.first }
        }
    }
}

extension RuleReachTable where Value == String {
    /// Every row of each key on a page, in row order. `opened` holds
    /// the page's rows as it was opened, by their id; `storedPage` and
    /// `storedBase` every value the files hold per key.
    static func pageRows(
        _ page: [KeyLayer],
        opened: [UUID: KeyBinding],
        storedPage: [String: [String]],
        storedBase: [String: [String]]
    ) -> [String: [KeyPageRow]] {
        var result: [String: [KeyPageRow]] = [:]
        for layer in page {
            for (key, row) in keyedRows(layer) {
                let old = row.isSequence ? nil : opened[row.id]
                var held = KeyPageRow(value: value(of: row), id: row.id)
                if let old, old.lua == row.lua {
                    held.was = old.combo
                } else if let old, !old.isSequence,
                    let was = Self.key(of: old, layer: layer.name),
                    storedPage[was]?.contains(old.combo) == true,
                    storedBase[was]?.contains(old.combo) != true
                {
                    held.ownBefore = KeyPageOrigin(key: was, value: old.combo)
                }
                result[key, default: []].append(held)
            }
        }
        return result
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
            // Less a further shared one this profile leaves out.
            let out = Set(baseExtras[key] ?? []).subtracting(
                values(key, for: profile)
            )
            target = (Self.allCombos(newBase)[key] ?? []).filter {
                !out.contains($0)
            }
        }
        let held = Self.allCombos(desired)[key] ?? []
        for value in (sharedExtras[profile]?[key] ?? [])
            + (extras[profile]?[key] ?? [])
        where !target.contains(value)
            && (held.contains(value)
                || baseExtras[key]?.contains(value) == true)
        {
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
                row.meta = row.meta.restoring(
                    old.meta,
                    whereUnchangedFrom: seen.meta
                )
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
