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

/// What a switch leaves on its chord, though `base` has one for it: a
/// row by its id, a gesture by its key.
public struct StayingChords: Equatable, Sendable {
    public var rows: Set<UUID> = []
    public var gestures: Set<LayerGestureKey> = []

    public init() {}
}

extension GuiConfig {
    /// Whether `row` has a gesture here. A page leaves a shipped one to
    /// its seed, so only an unbound entry says there is none.
    public func showsGesture(_ row: LayerGestureKey) -> Bool {
        if let entry = gesture[row.layer][row.key] {
            return entry.action != nil
        }
        return GestureSeeds.seeds(on: shortcutBase, layer: row.layer)[row.key]
            != nil
    }
}

extension ShortcutBaseSwitch {
    /// A layer no page has, for the switch a held gesture stands as.
    private static let nobody = "\u{1F}held"

    /// `apply`, where no row or gesture takes a chord of `held`.
    public static func apply(
        _ base: ShortcutBase,
        to config: inout GuiConfig,
        holding held: HeldChords,
        staying: StayingChords = StayingChords()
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
        where !config.showsGesture(row) {
            config.gesture[row.layer][row.key] = .bound(taken)
        }
        apply(base, to: &config, staying: staying)
        guard !held.isEmpty else { return }
        for at in config.layers.indices {
            config.layers[at].bindings.removeAll { stands.contains($0.id) }
        }
        config.gesture = config.gesture.removing(nobody, over: base)
    }
}

extension RuleReachSnapshot {
    /// The chords of the shared rows that `page`, one profile's, does not
    /// show, as the Save leaves them once the page is encoded. Another
    /// profile has the row there, and a shared one moved onto it would
    /// take the chord from that profile. The page's own rows stop for it
    /// too: one rule says which rows a switch moves.
    public func sharedChords(hiddenFrom page: GuiConfig) -> HeldChords {
        var held = HeldChords()
        for layer in keyBase {
            guard
                let shown = page.layers.first(where: { $0.name == layer.name })
            else { continue }
            held.rows[layer.name] = layer.bindings.filter { row in
                !row.combo.isEmpty
                    && !shown.bindings.contains {
                        KeyCombo.equivalent($0.combo, row.combo)
                    }
            }
        }
        let shared = gestures.gestureBase(
            original: storedGestureBase,
            shortcutBase: gestureShortcutBase
        )
        for layer in shared.layers {
            for (key, entry) in shared[layer].entries {
                let row = LayerGestureKey(layer, key)
                guard let action = entry.action, !page.showsGesture(row)
                else { continue }
                held.gestures[row] = action
            }
        }
        return held
    }
}
