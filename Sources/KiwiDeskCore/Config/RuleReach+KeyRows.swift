import Foundation

// An action's further rows (#4302). The key table files one value per
// action; a profile can hold more: a second chord, or the shared row
// in its own words. `extras` lists those, so no edit of the filed
// value takes one along or hands it to another profile.

/// A page's rows of one action, told apart by the files it was
/// opened from.
struct KeyRowSplit: Equatable {
    /// What the key table files for the page.
    var entry: String?
    /// The values that stand for the shared rows.
    var shared: [String]
    /// The values that are the profile's own.
    var own: [String]

    /// `page`'s values against the stored page's and the shared
    /// rows'. A value the page changed stands for the stored one it
    /// replaced, a shared one first, and one more than the files held
    /// is shared where the page holds a shared row or held none.
    init(page: [String], storedPage: [String], storedBase: [String]) {
        var free = page
        func take(_ value: String) -> String? {
            free.firstIndex(of: value).map { free.remove(at: $0) }
        }
        let wasShared = storedPage.filter(storedBase.contains)
        let wasOwn = storedPage.filter { !storedBase.contains($0) }
        var sharedNow = wasShared.map(take)
        var ownNow = wasOwn.map(take)
        for at in sharedNow.indices
        where sharedNow[at] == nil && !free.isEmpty {
            sharedNow[at] = free.removeFirst()
        }
        for at in ownNow.indices where ownNow[at] == nil && !free.isEmpty {
            ownNow[at] = free.removeFirst()
        }
        shared = sharedNow.compactMap { $0 }
        own = ownNow.compactMap { $0 }
        if wasShared.isEmpty && !wasOwn.isEmpty {
            own += free
            entry = ownNow[0]
        } else {
            shared += free
            let first = storedBase.first.flatMap {
                wasShared.firstIndex(of: $0)
            }
            entry =
                sharedNow.isEmpty
                ? shared.first : sharedNow[first ?? 0] ?? shared.first
        }
    }
}

extension RuleReachTable where Value == String {
    /// Each key's value as `page` holds it, for the encode: the row
    /// the files' own value stands for, never a further one.
    public static func entries(
        page: [KeyLayer],
        storedPage: [KeyLayer],
        storedBase: [KeyLayer]
    ) -> [String: String] {
        let storedPage = allCombos(storedPage)
        let storedBase = allCombos(storedBase)
        return allCombos(page).reduce(into: [:]) { result, held in
            result[held.key] =
                KeyRowSplit(
                    page: held.value,
                    storedPage: storedPage[held.key] ?? [],
                    storedBase: storedBase[held.key] ?? []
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
    func wordedAs(
        _ storedBase: [KeyLayer],
        unlessChangedFrom storedPage: [KeyLayer]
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
                    let theirs = shared[key], let ours = paged[key]
                else { return row }
                let same = theirs.first { $0.combo == row.combo }
                // A moved row stands for the first shared one.
                let old = same ?? theirs[0]
                guard let seen = ours.first(where: { $0.combo == old.combo })
                else { return same ?? row }
                var row = row
                if row.meta == seen.meta { row.meta = old.meta }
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
}
