import Foundation
import KiwiDeskCore

/// What an outside write did to one action on the edited page: the
/// chords it lost and the ones it gained (#4312).
struct MovedShortcut: Equatable {
    /// The value the key table files now; nil for an unbound one.
    var filed: String?
    var gone: Set<String> = []
    var added: Set<String> = []
}

/// An outside shortcut write laid under a dirty draft
/// (`adoptRuleKeep`).
extension SettingsModel {
    /// Files both sides' rows as a load does, once a write from outside
    /// moved some: a verb writes a plain Lua row, and a row that stays
    /// may be drawn elsewhere now (#4518). Both sides know one set of
    /// names, the draft's and the files' and any a rename gave, and both
    /// resize steps (#4456), so an undone edit leaves no row filed on
    /// one side alone.
    func fileShortcuts() {
        var names = config
        names.spaces += cleanConfig.spaces
        names.spaces += draftLog.renames.touchedSpaces
        names.layers += cleanConfig.layers
        let steps: Set = [
            config.settings.resizeStep, cleanConfig.settings.resizeStep,
        ]
        let open = nav.luaWell?.id
        for side in [\SettingsModel.config, \SettingsModel.cleanConfig] {
            KeybindingImportClassifier.classify(
                &self[keyPath: side],
                names: names,
                steps: steps,
                open: open
            )
        }
    }

    /// The shortcuts whose combos on `page` an outside write changed,
    /// by `layer␟lua` key.
    static func movedShortcuts(
        _ before: RuleReachSnapshot,
        _ after: RuleReachSnapshot,
        page: String
    ) -> [String: MovedShortcut] {
        let old = before.keyLayers
        let new = after.keyLayers
        var moved: [String: MovedShortcut] = [:]
        for key in Set(old.allKeys).union(new.allKeys) {
            let was = Set(old.values(key, for: page))
            let now = Set(new.values(key, for: page))
            guard was != now else { continue }
            moved[key] = MovedShortcut(
                filed: new.values(key, for: page).first,
                gone: was.subtracting(now),
                added: now.subtracting(was)
            )
        }
        return moved
    }

    /// `moved` for the draft's own rows: a shortcut a rename took off the
    /// page follows its move in `renames` instead (#4477).
    func followingDrops(
        _ moved: [String: MovedShortcut],
        _ renames: inout RenameRecord
    ) -> [String: MovedShortcut] {
        guard renames.hasDropped else { return moved }
        let opened = Dictionary(
            cleanConfig.layers.flatMap(\.bindings).map { ($0.id, $0.combo) },
            uniquingKeysWith: { first, _ in first }
        )
        var moved = moved
        for (key, move) in moved.sorted(by: { $0.key < $1.key })
        where !RuleReachTable<String>.isSequenceKey(key) {
            let parts = RuleReachTable<String>.keyParts(key)
            let left = renames.rechord(
                parts.lua,
                in: parts.layer,
                on: config,
                gone: move.gone,
                added: move.added,
                opened: opened,
                base: cleanConfig.shortcutBase
            )
            moved[key]?.gone = left.gone
            moved[key]?.added = left.added
        }
        return moved
    }

    /// Lays `moved` over `layers`, the newer act winning on the chords
    /// it changed and the draft keeping every other (#4312): a row
    /// opened on a chord that went takes a gained one, or goes; a
    /// gained one left over is added; and a gained chord is taken from
    /// any other action's row. A row is matched by the action it runs
    /// (`NavigationChords.sameAction`) and by its id in `opened`, the
    /// page the draft was read from; `drafted` is the draft itself,
    /// which both sides of the diff ask. `page` is the page as the files
    /// now hold it, whose rows bring their own words (#4302).
    static func takeShortcuts(
        _ moved: [String: MovedShortcut],
        page: [KeyLayer],
        opened: [KeyLayer],
        drafted: [KeyLayer],
        typing: UUID? = nil,
        into layers: inout [KeyLayer]
    ) {
        let was = Dictionary(
            opened.flatMap(\.bindings).map { ($0.id, $0.combo) },
            uniquingKeysWith: { first, _ in first }
        )
        for (key, move) in moved.sorted(by: { $0.key < $1.key }) {
            let parts = RuleReachTable<String>.keyParts(key)
            guard let at = layers.firstIndex(where: { $0.name == parts.layer })
            else { continue }
            // The page's rows, never fresh ones: the draft and the page it
            // was opened as must name a row alike.
            let onPage = KeyRowTable.rows(page).filter { $0.key == key }
                .map(\.binding)
            // A key sequence lands whole, on its leader (#3124).
            if RuleReachTable<String>.isSequenceKey(key) {
                RuleReachTable<String>.writeSequence(
                    &layers,
                    key: key,
                    value: move.filed
                )
                // The opened row's id, unless the draft moved that row:
                // an id names one row.
                let old = KeyRowTable.rows(opened).first { $0.key == key }?.id
                let isMoved = KeyRowTable.rows(drafted).contains {
                    $0.id == old && $0.key != key
                }
                let id = isMoved ? onPage.first?.id : old ?? onPage.first?.id
                for row in layers[at].bindings.indices
                where KeyRow(
                    layer: parts.layer,
                    binding: layers[at].bindings[row]
                ).key == key {
                    if let id { layers[at].bindings[row].id = id }
                }
                continue
            }
            let written = KeyBinding(combo: "", lua: parts.lua)
            func isAction(_ row: KeyBinding) -> Bool {
                NavigationChords.sameAction(row, written)
            }
            var rows = layers[at].bindings
            // The new row being typed in gives its chord up, and stays:
            // Cancel may take that row (#4521).
            for index in rows.indices
            where rows[index].id == typing && was[rows[index].id] == nil
                && move.added.contains(rows[index].combo)
            {
                rows[index].combo = ""
            }
            rows.removeAll {
                !isAction($0) && move.added.contains($0.combo)
            }
            var free = move.added.subtracting(
                rows.filter(isAction).map(\.combo)
            ).sorted()
            var kept: [KeyBinding] = []
            for var row in rows {
                if isAction(row), !move.added.contains(row.combo),
                    move.gone.contains(was[row.id] ?? row.combo)
                {
                    guard !free.isEmpty else { continue }
                    row.combo = free.removeFirst()
                }
                kept.append(row)
            }
            rows = kept
            // A row the draft added gives way to a gained chord too,
            // save the one being typed in.
            for index in rows.indices
            where isAction(rows[index]) && was[rows[index].id] == nil
                && !free.isEmpty && !move.added.contains(rows[index].combo)
                && rows[index].id != typing
            {
                rows[index].combo = free.removeFirst()
            }
            rows += free.compactMap { combo in
                onPage.first { $0.combo == combo }
            }
            layers[at].bindings = rows
        }
    }
}
