import Foundation
import KiwiDeskCore

/// A shortcut row's ↺ (#2412): one binding with the bindings its
/// chords moved between, or a whole layer, or one profile's
/// membership — against the saved layers as the draft's other edits
/// leave them, the rows' own baseline.
extension SettingsModel {
    /// The saved layers on the draft's shortcut base (#2460), under the
    /// page's names of Spaces, layers and lenses: a row put back with a
    /// name the draft renamed would be an edit of the shared row, for
    /// every profile (#4581). A lineup keeps its saved name, which the
    /// shared row has too.
    var revertBaseline: [KeyLayer] { drafted(diffBaseline, reachEdits) }

    /// `saved`'s layers once `edits` are through. The base goes first: a
    /// chord that a delete of the draft frees stays held (`HeldChords`),
    /// whichever of the two came first. A layer deleted and added again
    /// stays: the page has it.
    func drafted(_ saved: GuiConfig, _ edits: RuleReachEdits) -> [KeyLayer] {
        var saved = saved.onShortcutBase(config.shortcutBase)
        if let lenses = edits.lenses {
            saved.layers = lenses.drafted(saved.layers)
        }
        var names: [String: String] = [:]
        for (page, edit) in edits.layers {
            if let stored = edit.stored { names[stored] = page }
        }
        for name in edits.deletedLayers.keys where names[name] == nil {
            saved.layers = KeyLayerEdits.deleteLayer(
                in: saved.layers,
                named: name
            )
        }
        return KeyLayerEdits.renamingLayers(saved.layers, names)
    }

    /// Every layer as saved, the draft's layer edits gone and its other
    /// renames kept and recorded (#4581).
    func takeSavedLayers() {
        var edits = reachEdits
        let added = Set(edits.layers.values.compactMap(\.stored))
        let deleted = edits.deletedLayers.keys.filter { !added.contains($0) }
        edits.layers = [:]
        edits.deletedLayers = [:]
        for name in deleted { takeSavedGestures(of: name, edits) }
        var page = config
        page.layers = []
        // One by one onto the page so far: a record of a row whose twin
        // is not on it is dropped.
        for layer in drafted(cleanConfig, edits) {
            page.layers.append(
                draftLog.renames.take(layer, onto: page, from: cleanConfig)
            )
        }
        config.layers = page.layers
    }

    /// The name the baseline holds the page's layer `page` under.
    func savedLayerName(_ page: String) -> String {
        storedLayer(page) ?? page
    }

    /// The binding a binding row or a shortcut's reach row names.
    func revertedBinding(
        _ row: SettingsDiffRow
    ) -> (layer: String, lua: String)? {
        switch row.revert {
        case .binding(let layer, let lua):
            return (layer, lua)
        case .ruleReach(let key)
        where row.key == .shortcuts(.layers)
            && !RuleReachTable<String>.isSequenceKey(key):
            let parts = RuleReachTable<String>.keyParts(key)
            return (parts.layer, parts.lua)
        default:
            return nil
        }
    }

    /// The actions a binding's ↺ takes back, its own first.
    func revertActions(layer: String, lua: String) -> [String] {
        BindingRevertSet.walk(
            layer: layer,
            saved: layer,
            lua: lua,
            draft: config.layers,
            baseline: revertBaseline
        )
    }

    /// The names of the OTHER bindings, or Space renames, `row`'s ↺
    /// takes back, for its words — read from the walk the revert runs.
    func revertCompanions(_ row: SettingsDiffRow) -> [String] {
        if case .spaceName(let stored, _) = row.revert {
            return spaceNameCompanions(stored: stored)
        }
        guard let (layer, lua) = revertedBinding(row) else { return [] }
        let rows =
            (config.layers.first { $0.name == layer }?.pressBindings ?? [])
            + (revertBaseline.first { $0.name == layer }?.pressBindings
                ?? [])
        return revertActions(layer: layer, lua: lua).dropFirst()
            .compactMap { action in
                rows.first { $0.lua == action }.map {
                    KeybindingCatalog.localizedName(of: $0, config: config)
                }
            }
    }

    /// One binding back as saved, with its walk's set and their
    /// reach picks.
    func revertBinding(layer: String, lua: String) {
        let actions = revertActions(layer: layer, lua: lua)
        var edits = reachEdits
        edits.dropRows(
            BindingRevertSet.rowIDs(
                actions,
                layer: layer,
                saved: layer,
                draft: config.layers,
                baseline: revertBaseline
            )
        )
        config.layers = BindingRevertSet.restore(
            actions,
            layer: layer,
            saved: layer,
            draft: config.layers,
            baseline: revertBaseline
        )
        edits.pruneRows(to: config.layers)
        reachEdits = edits
    }

    /// Both sides of the layer edit a row names: a row naming one
    /// side of a rename finds the other.
    func layerRevertSides(
        stored: String?,
        page: String?
    ) -> (stored: String?, page: String?) {
        let page =
            page
            ?? reachEdits.layers.first { $0.value.stored == stored }?.key
        return (stored ?? page.flatMap(storedLayer), page)
    }

    /// Whether another draft layer now holds the saved name, so the
    /// layer cannot come back under it; its ↺ is not drawn.
    func layerRevertBlocked(stored: String?, page: String?) -> Bool {
        let sides = layerRevertSides(stored: stored, page: page)
        guard let stored = sides.stored, stored != sides.page else {
            return false
        }
        return config.layers.contains { $0.name == stored }
    }

    /// The layer a row names back as saved: the page's copy and
    /// every row switching to it go through the delete's own
    /// staging, the saved layer and its switch rows return, with the
    /// bindings their chords moved between. With `chordsStay`, an add of
    /// the layer (#4582), a shortcut that took a switch's chord keeps it.
    func revertLayer(
        stored: String?,
        page: String?,
        chordsStay: Bool = false
    ) {
        let sides = layerRevertSides(stored: stored, page: page)
        let delete = sides.stored.flatMap { reachEdits.deletedLayers[$0] }
        if let page = sides.page {
            turnOffGestures(toAdded: page, stored: sides.stored)
            if let stored = sides.stored {
                config.gesture = config.gesture.renaming(page, to: stored)
            }
        }
        var edits = reachEdits
        if let page = sides.page { dropDraftLayer(page, in: &edits) }
        if let stored = sides.stored {
            edits.deletedLayers[stored] = nil
            // In the files' names of Spaces and lineups, for the record
            // to follow them.
            let files = drafted(cleanConfig, edits)
            if let saved = files.first(where: { $0.name == stored }) {
                // A copy: only the returning layer's rows are new here.
                var renames = draftLog.renames
                var bare = config
                bare.layers = []
                let baseline = files.map {
                    renames.take($0, onto: bare, from: cleanConfig)
                }
                config.layers = KeyLayerEdits.insertLayer(
                    draftLog.renames.take(
                        saved,
                        onto: config,
                        from: cleanConfig
                    ),
                    into: config.layers,
                    order: baseline.map(\.name)
                )
                var back: [UUID] = []
                if !chordsStay {
                    let all = BindingRevertSet.restoreEverywhere(
                        KeybindingCatalog.switchLayerCommand(stored).lua,
                        draft: config.layers,
                        baseline: baseline,
                        saved: { $0 }
                    )
                    config.layers = all.layers
                    back = all.rows
                }
                // ↺ means as saved; an add leaves what was gone before.
                var gone: Set<UUID> = []
                if chordsStay {
                    let trashed = (edits.removal[.key] ?? [:]).keys
                    gone = Set(trashed.compactMap { UUID(uuidString: $0) })
                        .union(delete?.rows ?? [])
                }
                let rest = BindingRevertSet.restoreSwitches(
                    .layer(stored, of: baseline),
                    draft: config.layers,
                    baseline: baseline,
                    gone: gone
                )
                config.layers = rest.layers
                takeSavedGestures(of: stored, edits)
                if reachEdits.deletedLayers[stored] != nil {
                    restoreSwitchGestures(to: stored, edits)
                }
                edits.dropRows(
                    back + rest.back + rest.taken + saved.bindings.map(\.id)
                )
                // The other profiles keep the switch.
                for id in rest.taken where reachProfile != nil {
                    edits.removal[.key, default: [:]][id.uuidString] = .here
                }
            }
        }
        edits.pruneRows(to: config.layers)
        reachEdits = edits
        if let stored = sides.stored, let delete {
            keepGesturesHere(over: stored, besides: delete.gestures)
        }
    }

    /// One profile's membership of `page` — or the shared base's,
    /// for a nil `profile` — back to what the layer has without the
    /// draft's picks.
    func revertLayerMembers(page: String, profile: String?) {
        var bare = reachEdits
        bare.layers[page]?.members = nil
        guard let before = layerReach(page, edits: bare) else { return }
        if let profile {
            setLayerProfile(page, profile, before.users.contains(profile))
        } else {
            setLayerAllProfiles(page, before.shared)
        }
    }

    /// A binding row whose action is a layer's switch or a lens's
    /// toggle, of a layer or lens the draft renamed, deleted or
    /// created, reverts with that layer or lens, never alone — a
    /// lone revert would bring back a row for a name the page no
    /// longer has.
    func ownedRevert(_ revert: SettingsRowRevert) -> SettingsRowRevert {
        guard case .binding(_, let lua) = revert else { return revert }
        if let layer = KeyLayerEdits.switchTarget(of: lua),
            let owned = layerEditRevert(layer)
        {
            return owned
        }
        if let lens = KeybindingCatalog.lensTarget(of: lua),
            let owned = lensEditRevert(lens)
        {
            return owned
        }
        return revert
    }

    /// A draft layer holding the name wins over a deleted one of
    /// that name, whose ↺ a reused name blocks.
    func layerEditRevert(_ name: String) -> SettingsRowRevert? {
        if let edit = reachEdits.layers[name], edit.stored != name {
            return .layer(stored: edit.stored, page: name)
        }
        if reachEdits.deletedLayers[name] != nil {
            return .layer(stored: name, page: nil)
        }
        if reachEdits.layers.contains(where: {
            $0.value.stored == name && $0.key != name
        }) {
            return .layer(stored: name, page: nil)
        }
        return nil
    }
}

extension GuiConfig {
    /// This config with its rows moved onto `base` as the switch
    /// moves them (#2460) — the baseline the shortcut rows and their
    /// ↺ are read against.
    func onShortcutBase(_ base: ShortcutBase) -> GuiConfig {
        guard shortcutBase != base else { return self }
        var config = self
        ShortcutBaseSwitch.apply(base, to: &config)
        return config
    }
}
