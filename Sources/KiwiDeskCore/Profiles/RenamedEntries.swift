import Foundation

/// What a draft's renames made of the stored entries, for a profile
/// saved as new (#4441): it has the renamed Space, and the profile the
/// page was drawn from keeps the one it had, with its entries.
public struct RenamedEntries: Equatable, Sendable {
    /// A shortcut row as the files keep it, and as the page has it.
    public struct Key: Equatable, Sendable {
        public var layer: String
        public var stored: KeyBinding
        public var page: KeyBinding

        public init(layer: String, stored: KeyBinding, page: KeyBinding) {
            self.layer = layer
            self.stored = stored
            self.page = page
        }
    }

    public var appRules: [String: SpaceID] = [:]
    public var titledAppRules: [String: SpaceID] = [:]
    public var gestures: [String: GestureAction] = [:]
    public var keys: [Key] = []

    public init() {}

    public var isEmpty: Bool { self == RenamedEntries() }
}

extension RenameTrail {
    /// `page` with the names `stored` has, where a rename alone changed
    /// them; nil where none did. A key sequence is read end by end, and
    /// only while it has as many.
    public func takingBack(_ page: KeyBinding, to stored: KeyBinding)
        -> KeyBinding?
    {
        // Read by the walk below, so the two never count apart.
        func ends(_ binding: KeyBinding) -> [KeyBinding] {
            var ends: [KeyBinding] = []
            _ = binding.mappingEndKeys { row in
                ends.append(row)
                return row
            }
            return ends
        }
        let had = ends(stored)
        let has = ends(page)
        guard page.isSequence == stored.isSequence, had.count == has.count
        else { return nil }
        var at = 0
        var isTaken = false
        let result = page.mappingEndKeys { row in
            let old = had[at]
            at += 1
            guard renames(old.lua, to: row.lua) else { return row }
            isTaken = true
            var row = row
            if let name = LineupLuaArg.target(of: row.lua),
                row.label == LineupLuaArg.label(name)
            {
                row.label = old.label
            }
            row.lua = old.lua
            return row
        }
        return isTaken ? result : nil
    }
}

extension RuleReachSnapshot {
    /// Gives `name` alone the renamed `entries` in place of the shared
    /// ones it has.
    public mutating func give(_ entries: RenamedEntries, to name: String) {
        let alone = RuleReach.listed([name])
        for (key, space) in entries.appRules {
            appRules.apply(key, value: space, reach: alone, editing: name)
        }
        for (key, space) in entries.titledAppRules {
            titledAppRules.apply(
                key,
                value: space,
                reach: alone,
                editing: name
            )
        }
        for (key, action) in entries.gestures {
            gestures.apply(key, value: action, reach: alone, editing: name)
        }
        guard !entries.keys.isEmpty else { return }
        let opened = storedKeyLayers(for: name)
        var page = KeyPageDraft(
            profile: name,
            isLoaded: true,
            layers: opened,
            opened: opened,
            renames: .none
        )
        for at in page.layers.indices {
            for key in entries.keys where key.layer == page.layers[at].name {
                let rows = page.layers[at].bindings
                guard
                    let row = rows.firstIndex(where: {
                        $0.sameAction(as: key.stored)
                    })
                else { continue }
                var renamed = key.page
                renamed.id = rows[row].id
                page.layers[at].bindings[row] = renamed
                page.picks[renamed.id] = alone
                // The row a deleted Space of the new name left gives way.
                for left in rows
                where left.id != renamed.id && left.kind == .navigation
                    && renamed.kind == .navigation && !left.isSequence
                    && page.picks[left.id] == nil
                    && NavigationChords.sameAction(left, renamed)
                {
                    page.removals[left.id] = .here
                }
            }
            page.layers[at].bindings.removeAll {
                page.removals[$0.id] != nil && page.picks[$0.id] == nil
            }
        }
        encodeKeys(page)
    }
}
