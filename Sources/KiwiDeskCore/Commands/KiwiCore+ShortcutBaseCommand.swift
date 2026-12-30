import Foundation

/// `set_shortcut_base(base)` (#4363 ▸ Ruling): the "Shortcuts use"
/// switch and its Save in one, over the live profile's page.
extension KiwiCore {
    nonisolated static let setShortcutBaseCommand = "set_shortcut_base"

    func setShortcutBase(_ args: [JSONValue]) -> CommandResponse {
        guard let base = args.first?.stringValue.flatMap(ShortcutBase.init)
        else { return .expected(ShortcutBase.self) }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        do { try refuseNewerFiles() } catch {
            return .fail("shortcuts not saved: \(error)")
        }
        guard let (stored, name) = shortcutPage() else {
            return Self.noShortcutPage
        }
        // The switch rewrites every gesture, so one nobody saved would
        // be saved with it.
        guard
            !unkeptPaths(stored, name).contains(where: {
                $0.prefix(2).contains(KeepRoot.gesture)
            })
        else {
            return .fail(
                "a gesture has an unsaved change; keep or revert it first"
            )
        }
        let opened = storedPage(stored, name)
        var page = opened
        ShortcutBaseSwitch.apply(base, to: &page)
        var snapshot = stored
        if base != opened.shortcutBase {
            do {
                try snapshot.moveBases(with: page)
                snapshot.encode(page, opened: opened, for: name)
                try saveMovedBase(snapshot, for: name)
            } catch {
                return .fail("shortcuts not saved: \(error)")
            }
        }
        let was = Dictionary(
            opened.layers.flatMap(\.bindings).map { ($0.id, $0.combo) }
        ) { first, _ in first }
        return .ok(
            .object([
                "base": .string(base.rawValue),
                "moved": .number(
                    Double(
                        page.layers.flatMap(\.bindings).filter {
                            was[$0.id] != $0.combo
                        }.count
                    )
                ),
                "left": .array(
                    Self.keysLeft(by: page, name, in: snapshot)
                        + Self.gesturesLeft(by: page, name, in: snapshot)
                ),
                "rule_profiles": .array(
                    Self.profilesReached(by: snapshot, from: stored)
                        .map(JSONValue.string)
                ),
            ])
        )
    }

    /// What the running values hold and the files do not, over every
    /// setting a profile may own: a verb that writes from the files
    /// would lose it, or save it with its own change.
    func unkeptPaths(_ stored: RuleReachSnapshot, _ page: String)
        -> [[String]]
    {
        let live = JSONValue.object(KeepFamily.document { $0.live(self) })
        let files = JSONValue.object(
            KeepFamily.document { $0.stored(stored, page) }
        )
        return KeepFamily.diff(live, files)
            + KeepFamily.own(in: self).symmetricDifference(
                KeepFamily.own { $0.stored(stored, page) }
            )
    }

    /// `name`'s shortcuts and gestures as the files resolve them.
    private func storedPage(_ stored: RuleReachSnapshot, _ name: String)
        -> GuiConfig
    {
        var page = GuiConfig()
        page.spaces = capturedSpaces.map(\.id)
        page.shortcutBase = stored.gestureShortcutBase
        page.layers = stored.storedKeyLayers(for: name)
        page.gesture = stored.storedGestureBase.overlaid(
            by: stored.gestures.gestureOverride(for: name)
        )
        return page
    }

    /// Saves `snapshot` with its gestures live.
    private func saveMovedBase(
        _ snapshot: RuleReachSnapshot,
        for name: String
    ) throws {
        try withLiveGestures(
            Self.sharedGestures(of: snapshot),
            on: snapshot.gestureShortcutBase,
            own: snapshot.gestures.gestureOverride(for: name)
        ) {
            try saveRuleReach(snapshot, origin: .outside)
        }
    }

    private static func sharedGestures(of snapshot: RuleReachSnapshot)
        -> LayerGestures
    {
        snapshot.gestures.gestureBase(
            original: snapshot.storedGestureBase,
            shortcutBase: snapshot.gestureShortcutBase
        )
    }

    /// Runs `save` with these gestures live, since registering the keys
    /// resolves the running layer's; a save that fails puts the old ones
    /// back. A nil `base` leaves the one in use.
    func withLiveGestures(
        _ shared: LayerGestures,
        on base: ShortcutBase? = nil,
        own: LayerGestures?,
        _ save: () throws -> Void
    ) throws {
        let gestures = mouse.gestures
        let was = (
            shared: gestures.base, base: gestures.shortcutBase,
            own: gestures.profileOverride
        )
        let scroll = mouse.scroll.profileOverride
        applyGestures(
            base: shared,
            shortcutBase: base,
            profile: own,
            scrollProfile: scroll
        )
        do { try save() } catch {
            applyGestures(
                base: was.shared,
                shortcutBase: was.base,
                profile: was.own,
                scrollProfile: scroll
            )
            throw error
        }
    }

    // MARK: - What stayed

    /// The shortcuts still on the other base: `taken` where another row
    /// has the chord, `profile` for another profile's own row, which
    /// the switch never moves.
    private static func keysLeft(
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
        let taken = (page.layers + hidden).flatMap { layer in
            ShortcutBaseSwitch.kept(layer, onto: page.shortcutBase).map {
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
    private static func gesturesLeft(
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
        let shown = stays(page.gesture)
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
    fileprivate mutating func encode(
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
