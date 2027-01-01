import Foundation
import KiwiDeskCore

/// The chords a draft's delete took its own rows off (#4579). Until the
/// Save they are held: another profile may still have the row there, and
/// the delete can be taken back.
struct HeldChords {
    /// The rows, by the page's layer.
    var rows: [String: [KeyBinding]] = [:]
    var gestures: [LayerGestureKey] = []

    /// A layer no page has, for a gesture that stands for a deleted one.
    private static let nobody = "\u{1F}deleted"

    /// `page` moved onto `base`, where nothing takes a held chord.
    func move(_ page: GuiConfig, onto base: ShortcutBase) -> GuiConfig {
        var page = page
        for at in page.layers.indices {
            page.layers[at].bindings += rows[page.layers[at].name] ?? []
        }
        let holds = GestureAction.run(
            LuaAction(lua: KeyLayerEdits.switchLua(Self.nobody))
        )
        for row in gestures {
            page.gesture[row.layer][row.key] = .bound(holds)
        }
        ShortcutBaseSwitch.apply(base, to: &page)
        let held = Set(rows.values.joined().map(\.id))
        for at in page.layers.indices {
            page.layers[at].bindings.removeAll { held.contains($0.id) }
        }
        page.gesture = page.gesture.removing(Self.nobody, over: base)
        return page
    }
}

extension SettingsModel {
    /// What the draft's deleted layers and lenses held on the page's base:
    /// the saved rows and gestures that are gone with them, save one the
    /// user had trashed or moved.
    var heldChords: HeldChords {
        var bare = reachEdits
        let joined = Set(bare.layers.values.compactMap(\.stored))
        let deleted = bare.deletedLayers.keys.filter { !joined.contains($0) }
        guard !deleted.isEmpty || bare.lenses?.deleted.isEmpty == false
        else { return HeldChords() }
        bare.deletedLayers = bare.deletedLayers.filter {
            joined.contains($0.key)
        }
        bare.lenses?.deleted = []
        // Without the deleted layers themselves, whose names may be
        // another layer's by now.
        var files = cleanConfig
        files.layers.removeAll { deleted.contains($0.name) }
        for name in deleted { files.gesture[name] = GestureMap() }
        var held = HeldChords()
        let left = Set(
            (drafted(cleanConfig, reachEdits) + config.layers)
                .flatMap(\.bindings).map(\.id)
        )
        for layer in drafted(files, bare) {
            held.rows[layer.name] = layer.bindings.filter {
                !left.contains($0.id)
                    && reachEdits.removal[.key]?[$0.id.uuidString] == nil
            }
        }
        let before = savedGestures(bare, of: files)
        let after = savedGestures(of: cleanConfig)
        for layer in before.layers {
            for (key, entry) in before[layer].entries
            where entry.action != nil && after[layer][key]?.action == nil
                && config.gesture[layer][key]?.action == nil
            {
                let row = LayerGestureKey(layer, key)
                let subject = ReachSubject(family: .gesture, key: row.spelling)
                guard reachEdits.removal[.gesture]?[row.spelling] == nil,
                    !reachEdits.origins.values.contains(subject)
                else { continue }
                held.gestures.append(row)
            }
        }
        return held
    }
}
