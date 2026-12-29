import Foundation

/// What a page with renames shows, beside what it would without them, for
/// a profile saved as new (#4441): the profile the page was drawn from is
/// saved without them, and the new one gets what the page shows.
public struct RenamedEntries: Sendable {
    struct Change<Value: Sendable>: Sendable {
        var was: Value
        var now: Value
    }

    /// A shortcut of the page, or one a rename took off it.
    struct Key: Sendable {
        var layer: String
        var was: KeyBinding
        /// Nil for one off the page.
        var now: KeyBinding?
    }

    let appRules: [String: Change<SpaceID>]
    let titledAppRules: [String: Change<SpaceID>]
    let gestures: [String: Change<GestureAction>]
    let keys: [Key]
    /// For an entry the page does not show: the names the new profile
    /// lacks, as its rules and as its shortcuts have them.
    let names: PageRenames
    let keyNames: PageRenames

    /// `was` is `page` without what `record` holds
    /// (`RenameRecord.unrenaming`).
    public init(page: GuiConfig, was: GuiConfig, record: RenameRecord) {
        appRules = Self.changes(page, was) {
            AppRuleOverride.normalized(
                $0.appRules,
                normalizing: AppRuleOverride.bareKey
            )
        }
        titledAppRules = Self.changes(page, was) {
            AppRuleOverride.normalized(
                $0.titledAppRules,
                normalizing: AppTitleRule.normalizedRule
            )
        }
        gestures = Self.changes(page, was) {
            RuleReachTable<GestureAction>.gestureSeedsUnder(
                $0.gesture,
                shortcutBase: $0.shortcutBase
            )
        }
        let shown = page.layers.flatMap(\.bindings)
            .reduce(into: [UUID: KeyBinding]()) { $0[$1.id] = $1 }
        keys = was.layers.flatMap { layer in
            layer.bindings.map {
                Key(layer: layer.name, was: $0, now: shown[$0.id])
            }
        }
        names = Self.lacking(page, record.rules)
        keyNames = Self.lacking(page, record.keys)
    }

    private static func lacking(_ page: GuiConfig, _ half: RenameRecord.Half)
        -> PageRenames
    {
        let spaces = Set(page.spaces)
        let lineups = Set(page.lineups.map(\.name))
        return PageRenames(
            spaces: half.spaces.names.filter {
                !spaces.contains($0.key) && spaces.contains($0.value)
            },
            lineups: half.lineups.names.filter {
                !lineups.contains($0.key) && lineups.contains($0.value)
            }
        )
    }

    private static func changes<Value: Sendable>(
        _ page: GuiConfig,
        _ was: GuiConfig,
        _ entries: (GuiConfig) -> [String: Value]
    ) -> [String: Change<Value>] {
        let had = entries(was)
        return entries(page).reduce(into: [:]) { result, entry in
            guard let was = had[entry.key] else { return }
            result[entry.key] = Change(was: was, now: entry.value)
        }
    }
}

extension RuleReachSnapshot {
    /// Gives `name` alone what the page shows for each entry it has from
    /// the page's own profile, and the new name in one the page does not
    /// show. An entry only that profile has stays its own.
    public mutating func give(_ entries: RenamedEntries, to name: String) {
        let names = entries.names
        appRules.give(entries.appRules, to: name) { names.spaces[$0] ?? $0 }
        titledAppRules.give(entries.titledAppRules, to: name) {
            names.spaces[$0] ?? $0
        }
        gestures.give(entries.gestures, to: name) { names.renamed($0) }
        giveKeys(entries, to: name)
    }

    private mutating func giveKeys(
        _ entries: RenamedEntries,
        to name: String
    ) {
        let opened = storedKeyLayers(for: name)
        var page = KeyPageDraft(
            profile: name,
            isLoaded: true,
            layers: opened,
            opened: opened,
            renames: .none
        )
        for at in page.layers.indices {
            let layer = page.layers[at].name
            let gone = page.layers[at].give(
                entries.keys.filter { $0.layer == layer },
                entries.keyNames
            )
            for id in gone { page.removals[id] = .here }
            for (row, had) in zip(
                page.layers[at].bindings,
                opened[at].bindings.filter { !gone.contains($0.id) }
            ) where row != had {
                page.picks[row.id] = .listed([name])
            }
        }
        guard !page.picks.isEmpty || !page.removals.isEmpty else { return }
        encodeKeys(page)
    }
}

extension KeyLayer {
    /// Puts what the page shows in place of each row that is one of
    /// `keys`, and the new name in the rest; returns the rows that left,
    /// as their action has a key the page shows.
    fileprivate mutating func give(
        _ keys: [RenamedEntries.Key],
        _ names: PageRenames
    ) -> Set<UUID> {
        var left = keys
        var shown: [KeyBinding] = []
        var gone: Set<UUID> = []
        var others: Set<UUID> = []
        for at in bindings.indices {
            let row = bindings[at]
            if let match = left.firstIndex(where: {
                $0.was.sameAction(as: row)
            }) {
                guard var now = left.remove(at: match).now else {
                    // Another key of the page took its action.
                    gone.insert(row.id)
                    continue
                }
                now.id = row.id
                bindings[at] = now
                shown.append(now)
            } else {
                bindings[at] = Self.renamed(row, names)
                if bindings[at].lua != row.lua, row.kind == .navigation {
                    others.insert(row.id)
                }
            }
        }
        for row in bindings where others.contains(row.id) {
            let isShown = shown.contains {
                !$0.isSequence && !$0.combo.isEmpty
                    && NavigationChords.sameAction($0, row)
            }
            if isShown { gone.insert(row.id) }
        }
        bindings.removeAll { gone.contains($0.id) }
        return gone
    }

    private static func renamed(_ row: KeyBinding, _ names: PageRenames)
        -> KeyBinding
    {
        row.mappingEndKeys { end in
            var end = end
            let lua = names.renamed(end.lua)
            if let old = LineupLuaArg.target(of: end.lua),
                let new = LineupLuaArg.target(of: lua),
                end.label == LineupLuaArg.label(old)
            {
                end.label = LineupLuaArg.label(new)
            }
            end.lua = lua
            return end
        } ?? row
    }
}

extension RuleReachTable {
    fileprivate mutating func give(
        _ changes: [String: RenamedEntries.Change<Value>],
        to name: String,
        _ renamed: (Value) -> Value
    ) {
        for (key, held) in resolved(for: name) {
            let change = changes[key].flatMap { $0.was == held ? $0 : nil }
            let new = change?.now ?? renamed(held)
            guard new != held else { continue }
            apply(key, value: new, reach: .listed([name]), editing: name)
        }
    }
}
