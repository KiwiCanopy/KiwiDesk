import Foundation

/// Chords a page does not show and a switch of the shortcut base must
/// not move a row onto (#4579): another profile has a row there, or the
/// draft that took it off can be undone.
public struct HeldChords: Equatable, Sendable {
    /// The rows on them, by layer.
    public var rows: [String: [KeyBinding]]
    public var gestures: [LayerGestureKey: GestureAction]

    public init(
        rows: [String: [KeyBinding]] = [:],
        gestures: [LayerGestureKey: GestureAction] = [:]
    ) {
        self.rows = rows
        self.gestures = gestures
    }

    public var isEmpty: Bool {
        gestures.isEmpty && rows.values.allSatisfy(\.isEmpty)
    }
}

extension ShortcutBaseSwitch {
    /// A layer no page has, for the switch a held gesture stands as.
    private static let nobody = "\u{1F}held"

    /// `apply`, where no row or gesture takes a chord of `held`.
    public static func apply(
        _ base: ShortcutBase,
        to config: inout GuiConfig,
        holding held: HeldChords
    ) {
        // Rows of their own that run nothing, so the one key an action
        // may hold is never decided by a row the page does not show.
        var stands: Set<UUID> = []
        for at in config.layers.indices {
            for row in held.rows[config.layers[at].name] ?? [] {
                let stand = KeyBinding(combo: row.combo, lua: "")
                stands.insert(stand.id)
                config.layers[at].bindings.append(stand)
            }
        }
        let taken = GestureAction.run(
            LuaAction(lua: KeyLayerEdits.switchLua(nobody))
        )
        for row in held.gestures.keys
        where config.gesture[row.layer][row.key]?.action == nil {
            config.gesture[row.layer][row.key] = .bound(taken)
        }
        apply(base, to: &config)
        guard !held.isEmpty else { return }
        for at in config.layers.indices {
            config.layers[at].bindings.removeAll { stands.contains($0.id) }
        }
        config.gesture = config.gesture.removing(nobody, over: base)
    }
}

extension RuleReachSnapshot {
    /// The chords of the shared rows `profile` leaves out: the other
    /// profiles have a row there, so moving one of its own shared rows
    /// onto it would take the chord from them.
    public func chordsLeftOut(by profile: String?) -> HeldChords {
        guard let profile else { return HeldChords() }
        var held = HeldChords()
        let own = storedKeyLayers(for: profile)
        for layer in storedKeyBase {
            guard let mine = own.first(where: { $0.name == layer.name })
            else { continue }
            held.rows[layer.name] = layer.bindings.filter { row in
                !row.combo.isEmpty
                    && !mine.bindings.contains {
                        KeyCombo.equivalent($0.combo, row.combo)
                    }
            }
        }
        let override = gestures.gestureOverride(for: profile)
        for layer in storedGestureBase.layers {
            for (key, entry) in storedGestureBase[layer].entries {
                guard let action = entry.action,
                    override?[layer][key] == .unbound
                else { continue }
                held.gestures[LayerGestureKey(layer, key)] = action
            }
        }
        return held
    }
}
