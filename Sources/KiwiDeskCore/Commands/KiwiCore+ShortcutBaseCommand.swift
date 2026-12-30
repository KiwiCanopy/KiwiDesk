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
        guard gesturesAreSaved(stored, name) else {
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

    /// Whether the live gestures are the files': the switch rewrites
    /// both, so a change nobody saved would be saved with it.
    func gesturesAreSaved(_ stored: RuleReachSnapshot, _ name: String)
        -> Bool
    {
        let live = mouse.gestures
        let own = stored.gestures.gestureOverride(for: name)
        func rows(_ maps: LayerGestures) -> [String: GestureAction] {
            RuleReachTable<GestureAction>.gestureSeedsUnder(
                maps,
                shortcutBase: stored.gestureShortcutBase
            )
        }
        return rows(live.base) == rows(stored.storedGestureBase)
            && rows(live.base.overlaid(by: live.profileOverride))
                == rows(stored.storedGestureBase.overlaid(by: own))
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

    /// Saves `snapshot` with the live gestures on it first, since
    /// registering the keys resolves the running layer's; a failed save
    /// puts them back.
    private func saveMovedBase(
        _ snapshot: RuleReachSnapshot,
        for name: String
    ) throws {
        let gestures = mouse.gestures
        let (map, own) = (gestures.base, gestures.profileOverride)
        let was = gestures.shortcutBase
        let scroll = mouse.scroll.profileOverride
        applyGestures(
            base: snapshot.gestures.gestureBase(
                original: snapshot.storedGestureBase,
                shortcutBase: snapshot.gestureShortcutBase
            ),
            shortcutBase: snapshot.gestureShortcutBase,
            profile: snapshot.gestures.gestureOverride(for: name),
            scrollProfile: scroll
        )
        do { try saveRuleReach(snapshot, origin: .outside) } catch {
            applyGestures(
                base: map,
                shortcutBase: was,
                profile: own,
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
        let taken = Set(page.gesture.layers).union([KeyLayer.defaultName])
            .sorted().flatMap { layer in
                GestureBaseSwitch.kept(
                    in: GestureSeeds.resolved(
                        base: page.gesture[layer],
                        profile: nil,
                        shortcutBase: base,
                        layer: layer
                    ),
                    onto: base
                ).map { entry($0.key, layer, ["reason": .string("taken")]) }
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
