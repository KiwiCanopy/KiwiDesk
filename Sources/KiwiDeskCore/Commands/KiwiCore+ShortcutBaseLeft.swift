import Foundation

/// What `set_shortcut_base` leaves on the other base (#4363).
extension KiwiCore {
    /// The shortcuts still on the other base: `taken` where another row
    /// has the chord, `profile` for another profile's own row, which
    /// the switch never moves.
    static func keysLeft(
        by page: GuiConfig,
        _ name: String,
        in snapshot: RuleReachSnapshot
    ) -> [JSONValue] {
        func entry(
            _ row: KeyBinding,
            _ layer: String,
            _ more: [String: JSONValue]
        )
            -> JSONValue
        {
            var entry = shortcutEntry(row).objectValue ?? [:]
            entry["layer"] = .string(layer)
            return .object(entry.merging(more) { $1 })
        }
        // A shared row the page leaves out is on no page, and can stay
        // for the same reason.
        let shown = Set(
            page.layers.flatMap { layer in
                layer.bindings.map { [layer.name, $0.combo, $0.lua] }
            }
        )
        let hidden = snapshot.keyBase.map { layer in
            var layer = layer
            layer.bindings.removeAll {
                shown.contains([layer.name, $0.combo, $0.lua])
            }
            return layer
        }
        let held = snapshot.sharedChords(hiddenFrom: page).rows
        let pages = page.layers.map { layer in
            (layer, held[layer.name] ?? [])
        }
        let taken = (pages + hidden.map { ($0, []) }).flatMap { layer, held in
            var holders = layer
            holders.bindings += held
            return ShortcutBaseSwitch.kept(
                holders,
                onto: page.shortcutBase
            ).filter { stuck in
                layer.bindings.contains { $0.id == stuck.row.id }
            }.map {
                entry($0.row, layer.name, ["reason": .string("taken")])
            }
        }
        let others = snapshot.keyLayers.profiles.filter { $0 != name }
        return taken
            + others.flatMap { other in
                (snapshot.keyOverride(for: other)?.layers ?? [])
                    .flatMap { layer in
                        layer.bindings.filter {
                            moves($0, onto: page.shortcutBase)
                        }.map {
                            entry(
                                $0,
                                layer.name,
                                [
                                    "reason": .string("profile"),
                                    "profile": .string(other),
                                ]
                            )
                        }
                    }
            }
    }

    private static func moves(_ row: KeyBinding, onto base: ShortcutBase)
        -> Bool
    {
        KeyCombo.parse(row.combo).flatMap {
            ShortcutBase.moved($0, to: base)
        } != nil
    }

    /// `keysLeft` for the gestures, each by its input and keys.
    static func gesturesLeft(
        by page: GuiConfig,
        _ name: String,
        in snapshot: RuleReachSnapshot
    ) -> [JSONValue] {
        func entry(
            _ key: GestureKey,
            _ layer: String,
            _ more: [String: JSONValue]
        ) -> JSONValue {
            .object(
                [
                    "gesture": .string(key.input.rawValue),
                    "keys": .string(key.chord.spelling),
                    "layer": .string(layer),
                ].merging(more) { $1 }
            )
        }
        let base = page.shortcutBase
        func stays(_ maps: LayerGestures) -> [(GestureKey, String)] {
            Set(maps.layers).union([KeyLayer.defaultName]).sorted()
                .flatMap { layer in
                    GestureBaseSwitch.kept(
                        in: GestureSeeds.resolved(
                            base: maps[layer],
                            profile: nil,
                            shortcutBase: base,
                            layer: layer
                        ),
                        onto: base
                    ).map { ($0.key, layer) }
                }
        }
        // A shared gesture the page replaces or leaves out can stay for
        // the same reason.
        var holders = page.gesture
        let held = snapshot.sharedChords(hiddenFrom: page).gestures
        for (row, action) in held
        where holders[row.layer][row.key]?.action == nil {
            holders[row.layer][row.key] = .bound(action)
        }
        let shown = stays(holders).filter { key, layer in
            held[LayerGestureKey(layer, key)] == nil
        }
        let hidden = stays(sharedGestures(of: snapshot)).filter { row in
            !shown.contains { $0 == row }
        }
        let taken = (shown + hidden).map {
            entry($0.0, $0.1, ["reason": .string("taken")])
        }
        let table = snapshot.gestures
        return taken
            + table.profiles.filter { $0 != name }.flatMap { other in
                (table.gestureOverride(for: other)?.maps ?? [:])
                    .sorted { $0.key < $1.key }.flatMap { layer, map in
                        map.entries.sorted { $0.key < $1.key }.filter {
                            $0.value.action != nil
                                && ShortcutBase.moved($0.key, to: base) != nil
                        }.map {
                            entry(
                                $0.key,
                                layer,
                                [
                                    "reason": .string("profile"),
                                    "profile": .string(other),
                                ]
                            )
                        }
                    }
            }
    }
}

extension RuleReachSnapshot {
    /// Encodes the live profile's `page` over the moved files, its rows
    /// at their default reach, as a Save of the switch alone does.
    mutating func encode(
        _ page: GuiConfig,
        opened: GuiConfig,
        for name: String
    ) {
        encodeKeys(
            KeyPageDraft(
                profile: name,
                isLoaded: true,
                layers: page.layers,
                opened: opened.layers,
                renames: .none
            )
        )
        let rows = gestures.pageRows(
            page.gesture,
            layers: page.layers.map(\.name),
            shortcutBase: page.shortcutBase,
            editing: name
        )
        gestures = RuleReachDraft.encode(
            gestures,
            current: rows,
            editing: name,
            isLoaded: true,
            reach: gestures.scoped(
                [:],
                page: rows,
                layers: layerTable,
                editing: name,
                isLoaded: true
            ),
            removal: [:]
        )
    }
}
