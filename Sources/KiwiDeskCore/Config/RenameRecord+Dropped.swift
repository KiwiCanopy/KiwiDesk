import Foundation

/// The shortcuts a rename took off the page because another one had the
/// same action by then (#4441, ▸ Ruling). Each counts only while that
/// other one stands as the rename left it.
extension RenameRecord {
    struct Dropped: Equatable, Sendable {
        /// The shortcut as it was without any rename.
        var row: KeyBinding
        /// The row that kept the action.
        var keeper: UUID
        /// The "Shortcuts use" base the row's chord was on.
        var base: ShortcutBase
    }

    /// Records each row `names` took off `before`, and answers the places
    /// of the rows that kept the actions.
    mutating func drop(
        _ names: PageRenames,
        from before: GuiConfig,
        to after: GuiConfig
    ) -> Set<Place> {
        dropped = dropped.filter { keeper(of: $0, on: before) != nil }
        let left = Set(after.layers.flatMap(\.bindings).map(\.id))
        var keepers: Set<Place> = []
        for layer in before.layers {
            let rows = after.layers.first { $0.name == layer.name }?.bindings
            for row in layer.bindings
            where !left.contains(row.id) && !row.combo.isEmpty {
                var now = row
                now.lua = names.renamed(row.lua)
                // A lineup's may be a Lua binding (`LineupLuaArg`).
                let same = (rows ?? []).filter {
                    NavigationChords.sameAction($0, now)
                }
                guard
                    let keeper = same.first(where: {
                        $0.kind == .navigation
                    }) ?? same.first
                else { continue }
                // What `row` kept off the page stays off for `keeper`.
                for at in dropped.indices where dropped[at].keeper == row.id {
                    dropped[at].keeper = keeper.id
                }
                dropped.append(
                    Dropped(
                        row: unrenamed(row),
                        keeper: keeper.id,
                        base: before.shortcutBase
                    )
                )
                keepers.insert(Place(keeper))
            }
        }
        return keepers
    }

    /// The layer of `page` whose row keeps `gone` off it, nil where the
    /// row went, lost its key or runs something else by now.
    private func keeper(of gone: Dropped, on page: GuiConfig) -> Int? {
        page.layers.firstIndex { layer in
            layer.bindings.contains {
                $0.id == gone.keeper && !$0.combo.isEmpty
                    && keyHalf.texts[Place($0)]?.now == $0.lua
            }
        }
    }

    /// The rows to put back on `page`, by layer: each on the page's base
    /// as the "Shortcuts use" switch moves a row, and none on a chord
    /// that has another shortcut by now or for an action that has one.
    func returning(to page: GuiConfig) -> [[KeyBinding]] {
        var back = page.layers.map { _ in [KeyBinding]() }
        let shown = Set(page.layers.flatMap(\.bindings).map(\.id))
        for gone in dropped where !shown.contains(gone.row.id) {
            guard let at = keeper(of: gone, on: page) else { continue }
            let isActed = page.layers[at].bindings.contains {
                $0.kind == .navigation && gone.row.kind == .navigation
                    && NavigationChords.sameAction(unrenamed($0), gone.row)
            }
            guard !isActed else { continue }
            let rows = page.layers[at].bindings + back[at]
            if let free = Self.free(gone, beside: rows, on: page.shortcutBase)
            {
                back[at].append(free)
            }
        }
        return back
    }

    /// `gone`'s row on `base`, or on its own chord where `rows` have that
    /// one; nil where they have both.
    private static func free(
        _ gone: Dropped,
        beside rows: [KeyBinding],
        on base: ShortcutBase
    ) -> KeyBinding? {
        let moved = gone.base == base ? [] : [base.rebased(gone.row)]
        return (moved + [gone.row]).first { row in
            !rows.contains { sameChord($0.combo, row.combo) }
        }
    }

    /// `layers`, what an outside change made of `page`'s, with the rows
    /// only a row it removed kept off the page, under the page's names.
    public mutating func freeing(
        _ layers: [KeyLayer],
        from page: GuiConfig
    ) -> [KeyLayer] {
        var layers = layers
        let shown = Set(layers.flatMap(\.bindings).map(\.id))
        var waiting: [Dropped] = []
        for var gone in dropped {
            guard !shown.contains(gone.keeper),
                let index = keeper(of: gone, on: page),
                let at = layers.firstIndex(where: {
                    $0.name == page.layers[index].name
                })
            else {
                waiting.append(gone)
                continue
            }
            let rows = layers[at].bindings
            var named = gone.row
            named.lua = keyHalf.pageNames.renamed(named.lua)
            if let other = rows.first(where: {
                !$0.combo.isEmpty && NavigationChords.sameAction($0, named)
            }) {
                gone.keeper = other.id
                // `keeper(of:on:)` reads it; a row added since has none.
                keyHalf.texts[Place(other)] = Text(
                    was: unrenamed(other).lua,
                    now: other.lua
                )
                waiting.append(gone)
            } else if let free = Self.free(
                gone,
                beside: rows,
                on: page.shortcutBase
            ) {
                layers[at].bindings.append(take(free))
            }
        }
        dropped = waiting
        return layers
    }

    private static func sameChord(_ a: String, _ b: String) -> Bool {
        guard let left = KeyCombo.parse(a), let right = KeyCombo.parse(b)
        else { return a == b }
        return left.registered == right.registered
    }

    /// Follows an outside move of `lua`'s chords in `layer` for the rows
    /// a rename took off `page`: one whose chord went takes a gained one,
    /// or ends. Answers the move with those chords out of it. `opened`
    /// has each row's chord as the page was read, on `base`.
    public mutating func rechord(
        _ lua: String,
        in layer: String,
        on page: GuiConfig,
        gone: Set<String>,
        added: Set<String>,
        opened: [UUID: String],
        base: ShortcutBase
    ) -> (gone: Set<String>, added: Set<String>) {
        var gone = gone
        var added = added
        let action = KeyBinding(combo: "", lua: lua)
        var ended: Set<UUID> = []
        for at in dropped.indices {
            let row = dropped[at].row
            guard let combo = opened[row.id], gone.contains(combo),
                NavigationChords.sameAction(row, action),
                let index = keeper(of: dropped[at], on: page),
                page.layers[index].name == layer
            else { continue }
            gone.remove(combo)
            guard let next = added.min() else {
                ended.insert(row.id)
                continue
            }
            added.remove(next)
            dropped[at].row.combo = next
            dropped[at].base = base
        }
        dropped.removeAll { ended.contains($0.row.id) }
        return (gone, added)
    }

    public var hasDropped: Bool { !dropped.isEmpty }

    /// Ends the record of each row `page` has again: a later edit of it
    /// is no rename's.
    public mutating func prune(to page: GuiConfig) {
        let shown = Set(page.layers.flatMap(\.bindings).map(\.id))
        dropped.removeAll { shown.contains($0.row.id) }
    }

    /// Ends the record of each row naming one of `spaces`, whose
    /// shortcuts left every file.
    public mutating func drop(naming spaces: Set<SpaceID>) {
        dropped.removeAll { $0.row.names(spaces) }
    }
}
