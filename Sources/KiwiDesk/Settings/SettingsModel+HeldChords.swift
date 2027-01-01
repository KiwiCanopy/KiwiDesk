import Foundation
import KiwiDeskCore

extension SettingsModel {
    /// `saved` on the page's shortcut base. A replay holds what the
    /// switch on the page held, or a row that stayed reads as an edit.
    func onPageBase(_ saved: GuiConfig) -> GuiConfig {
        guard saved.shortcutBase != config.shortcutBase else { return saved }
        var saved = saved
        ShortcutBaseSwitch.apply(
            config.shortcutBase,
            to: &saved,
            holding: storedHeldChords
        )
        return saved
    }

    /// The page's rows and gestures that are on their saved chord, where
    /// `base` is the saved one: the user put them there, not the switch,
    /// so its way back moves none of them (#4594).
    func savedChords(on base: ShortcutBase) -> StayingChords {
        var staying = StayingChords()
        guard base == cleanConfig.shortcutBase else { return staying }
        let saved = Dictionary(
            cleanConfig.layers.flatMap(\.bindings).map { ($0.id, $0.combo) }
        ) { first, _ in first }
        for row in config.layers.flatMap(\.bindings) {
            guard let combo = saved[row.id],
                KeyCombo.equivalent(combo, row.combo)
            else { continue }
            staying.rows.insert(row.id)
        }
        for layer in config.gesture.layers {
            for key in config.gesture[layer].entries.keys {
                let row = LayerGestureKey(layer, key)
                let was = LayerGestureKey(savedLayerName(layer), key)
                let subject = ReachSubject(family: .gesture, key: row.spelling)
                guard cleanConfig.showsGesture(was),
                    storedRule(of: subject) == subject
                else { continue }
                staying.gestures.insert(row)
            }
        }
        return staying
    }

    /// What the saved page does not show of the files as read.
    var storedHeldChords: HeldChords {
        guard reachProfile != nil else { return HeldChords() }
        return ruleReachStored?.sharedChords(hiddenFrom: cleanConfig)
            ?? HeldChords()
    }

    /// The chords nothing may move onto with the page's base: of each
    /// shared row that a Save of the draft would leave and the page does
    /// not show, whatever took it off, and of what a deleted layer's or
    /// lens's way back returns.
    var heldChords: HeldChords {
        var held =
            reachProfile == nil
            ? nil : encodedReach?.sharedChords(hiddenFrom: config)
        let back = chordsOfDeletes
        for (layer, rows) in back.rows {
            held?.rows[layer, default: []] += rows
        }
        held?.gestures.merge(back.gestures) { own, _ in own }
        return held ?? back
    }

    /// The chords of the saved rows and gestures that left the page with
    /// a deleted layer or lens, save one trashed for every profile.
    private var chordsOfDeletes: HeldChords {
        var bare = reachEdits
        let joined = Set(bare.layers.values.compactMap(\.stored))
        let deleted = bare.deletedLayers.keys.filter { !joined.contains($0) }
        let trashed = [RuleFamily.key, .gesture].flatMap { family in
            (bare.removal[family] ?? [:]).filter {
                switch $0.value {
                case .everywhere, .shared: false
                case .here, .from: true
                }
            }
            .keys
        }
        guard
            !deleted.isEmpty || bare.lenses?.deleted.isEmpty == false
        else { return HeldChords() }
        bare.deletedLayers = bare.deletedLayers.filter {
            joined.contains($0.key)
        }
        bare.lenses?.deleted = []
        // Without the deleted layers themselves, whose names may be
        // another layer's by now.
        let out = storedHeldChords
        var files = cleanConfig
        for at in files.layers.indices {
            files.layers[at].bindings += Self.apart(
                out.rows[files.layers[at].name] ?? []
            )
        }
        for (row, action) in out.gestures {
            files.gesture[row.layer][row.key] = .bound(action)
        }
        files.layers.removeAll { deleted.contains($0.name) }
        for name in deleted { files.gesture[name] = GestureMap() }
        var held = HeldChords()
        let shown = Set(config.layers.flatMap(\.bindings).map(\.id))
        let gone = reachEdits.deletedLayers.values.reduce(Set<UUID>()) {
            $0.union($1.rows)
        }
        let left = Set(
            drafted(cleanConfig, reachEdits).flatMap(\.bindings).map(\.id)
        )
        for layer in drafted(files, bare) {
            held.rows[layer.name] = layer.bindings.filter {
                let row = $0.id.uuidString
                guard !shown.contains($0.id) else { return false }
                return reachEdits.removal[.key]?[row] == nil
                    ? !left.contains($0.id) && !gone.contains($0.id)
                    : trashed.contains(row)
            }
        }
        let before = savedGestures(bare, of: files)
        let after = savedGestures(of: cleanConfig)
        for layer in before.layers {
            for (key, entry) in before[layer].entries {
                let row = LayerGestureKey(layer, key)
                guard let action = entry.action, !config.showsGesture(row)
                else { continue }
                let subject = ReachSubject(family: .gesture, key: row.spelling)
                let isHeld =
                    reachEdits.removal[.gesture]?[row.spelling] == nil
                    ? after[layer][key]?.action == nil
                    : trashed.contains(row.spelling)
                guard isHeld, !reachEdits.origins.values.contains(subject)
                else { continue }
                held.gestures[row] = action
            }
        }
        return held
    }

    /// Rows left out by the profile, which share no id with its own and
    /// never count as an action's second key.
    private static func apart(_ rows: [KeyBinding]) -> [KeyBinding] {
        rows.map {
            var row = $0
            row.id = UUID()
            if row.kind == .navigation { row.kind = .custom }
            return row
        }
    }
}
