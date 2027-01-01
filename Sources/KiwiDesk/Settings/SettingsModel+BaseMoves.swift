import Foundation
import KiwiDeskCore

/// What a staged "Shortcuts use" switch moved because a deleted layer's
/// switch was gone (#4579).
extension SettingsModel {
    /// Ahead of layer `stored`'s return: each shortcut and gesture the
    /// base moved onto the chord of a switch to it goes back to its own.
    /// The user took no chord there, and a shared one left on it would be
    /// an edit for every profile.
    func takeBackBaseMoves(
        over stored: String,
        _ edits: inout RuleReachEdits
    ) {
        guard let base = switchedShortcutBase else { return }
        let switchTo = KeyLayerEdits.switchLua(stored)
        let removed = edits.removal[.key] ?? [:]
        for kept in cleanConfig.layers.flatMap({
            ShortcutBaseSwitch.kept($0, onto: base)
        })
        where kept.holder.lua == switchTo
            && removed[kept.holder.id.uuidString] == nil
        {
            for at in config.layers.indices {
                let rows = config.layers[at].bindings
                guard
                    let row = rows.firstIndex(where: {
                        $0.id == kept.row.id
                            && KeyCombo.equivalent($0.combo, kept.target)
                    })
                else { continue }
                config.layers[at].bindings[row].combo = kept.row.combo
            }
        }
        for layer in cleanConfig.gesture.layers {
            let moved = GestureBaseSwitch.move(
                cleanConfig.gesture[layer],
                from: cleanConfig.shortcutBase,
                onto: base,
                layer: layer
            )
            let page =
                edits.layers.first { $0.value.stored == layer }?.key ?? layer
            for kept in moved.kept
            where cleanConfig.gesture[layer][kept.holder]?.action?
                .layerSwitches.contains(stored) == true
            {
                takeBack(
                    LayerGestureKey(page, kept.target),
                    to: LayerGestureKey(page, kept.key),
                    &edits
                )
            }
        }
    }

    /// The page's gesture on `now` back on `was`, with its reach pick and
    /// its record of a rename. One the user trashed stays away.
    private func takeBack(
        _ now: LayerGestureKey,
        to was: LayerGestureKey,
        _ edits: inout RuleReachEdits
    ) {
        guard config.gesture[was.layer][was.key]?.action == nil,
            edits.removal[.gesture]?[was.spelling] == nil,
            let entry = config.gesture[now.layer][now.key],
            entry.action != nil
        else { return }
        config.gesture[was.layer][was.key] = entry
        config.gesture[now.layer][now.key] = nil
        let from = ReachSubject(family: .gesture, key: now.spelling)
        let to = ReachSubject(family: .gesture, key: was.spelling)
        edits.origins[from] = nil
        if let pick = edits.reach[.gesture]?.removeValue(forKey: from.key) {
            edits.reach[.gesture]?[to.key] = pick
        }
        draftLog.renames.move(
            .init(.gesture, from.key),
            to: .init(.gesture, to.key)
        )
    }
}
