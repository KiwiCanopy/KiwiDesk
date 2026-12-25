import AppKit
import KiwiDeskCore

/// The key panel's Shortcuts side (#2246): the sheet it reads, and
/// its bridge into Settings.
extension JumpPanelController {
    func wireShortcuts(_ model: JumpModel) {
        model.shortcutsDoors.load = { [weak self] in self?.buildReference() }
        // No distrust: a close arms none, and the next own report
        // is Settings coming forward (#952).
        model.shortcutsDoors.edit = { [weak self] in
            guard let self, self.dismiss(distrusting: false) else { return }
            self.onEditShortcuts()
        }
    }

    /// A layer switch (#603) re-reads what the open panel shows
    /// from the layer: the switch's chords on any side, and the
    /// sheet where it shows.
    func reloadShortcutsIfShown() {
        guard isOpen, let model = currentModel else { return }
        readLayer(into: model)
        if model.scope == .shortcuts { model.reloadShortcuts() }
    }

    /// The sides changed while the panel is up (#4166): it shows
    /// the ones that are on, and leaves one that went off. `isUp`,
    /// since a change can land before the turn the panel opens in.
    func sidesChanged() {
        guard isUp, let model = currentModel,
            model.sides != core.kiwiHubSides
        else { return }
        model.sides = core.kiwiHubSides
        // An off side's chord is no longer KiwiDesk's.
        readLayer(into: model)
        if let first = model.sides.first, !model.sides.contains(model.scope) {
            model.setScope(first)
        } else if model.scope == .shortcuts {
            model.reloadShortcuts()
        }
    }

    /// Builds the shortcuts reference for the active key layer
    /// (`ShortcutsReferenceBuilder`, #820).
    func buildReference() -> ShortcutsReference? {
        Self.reference(core: core, gestures: true, dropsOpeners: true)
    }

    /// The reference for what `stepping` makes of the active layer —
    /// the layer itself, or the step of a key sequence the hint
    /// panel lists (#1871) — nil where it makes nothing. `gestures`
    /// adds the gesture badges and rows, which KiwiHub's sheet draws
    /// and the hint panel never does (#3380, #3428). `dropsOpeners`
    /// leaves out KiwiHub's openers, which the Shortcuts side's
    /// switch already names and the hint panel lists (#2246, #3695).
    static func reference(
        core: KiwiCore,
        gestures: Bool,
        dropsOpeners: Bool,
        stepping: (KeyLayer) -> KeyLayer? = { $0 }
    ) -> ShortcutsReference? {
        var layers: [KeyLayer]
        let activeLayer: String
        let config: GuiConfig
        var unread: [UnreadChord] = []
        if let snapshot = core.liveKeybindingSnapshot() {
            layers = snapshot.keyLayers
            activeLayer = snapshot.activeLayerName
            config =
                snapshot.isLuaOwned
                ? core.liveShortcutContext() : core.loadGuiConfig()
            if snapshot.isLuaOwned {
                // Recovered bodies arrive as raw Lua; sort the ones
                // the catalog knows into its bands, as Settings ▸
                // Import does (#2482).
                var classified = config
                classified.layers = layers
                KeybindingImportClassifier.classify(&classified)
                layers = classified.layers
                unread = snapshot.unreadChords(in: activeLayer)
            }
        } else if core.isGuiManaged,
            let raw = core.persistedGuiConfig()
        {
            // No live VM, so no load recorded an owner and the
            // file's is the only answer.
            // Paused (no Accessibility): the engine discovered no
            // spaces, so loadGuiConfig would overlay an EMPTY live
            // space list and misfile every space shortcut into
            // Custom — read the persisted gui.json directly.
            layers = raw.layers
            activeLayer = raw.layers.first?.name ?? KeyLayer.defaultName
            config = raw
        } else {
            return nil
        }
        guard
            let layer = stepping(
                layers.first { $0.name == activeLayer }
                    ?? layers.first
                    ?? KeyLayer.defaultLayer
            )?
            // Nothing that opens an off side is listed (#4166).
            .mappingActions({ core.opensOffKiwiHubSide($0.lua) ? nil : $0 })
        else { return nil }
        // Two-source read: layers supply bindings; config supplies
        // spaces/icons/step for candidate rows. A transient
        // disagreement can only MISFILE a binding (into Inactive
        // or Custom), never hide or invent one — safe for a
        // read-only glance, and a layer switch re-reads the sheet
        // (#820, #2246).
        let desktops = core.desktopReading()
        let reference = ShortcutsReferenceBuilder.build(
            layer: layer,
            // Every live Space, so a temporary or held Space's
            // working chord files beside the others, not under
            // Inactive (#1827).
            spaces: core.liveOnlySpaces.shortcutSpaces(
                after: config.spaces
            ),
            spaceIcons: config.settings.spaceIcons,
            desktops: core.bindableDesktops(in: desktops),
            landings: core.desktopLandings(in: desktops),
            movesToDesktops: core.canMoveToDesktops,
            resizeStep: Int(config.settings.resizeStep),
            layerNames: layers.map(\.name),
            layerIcons: KeyLayer.icons(of: layers),
            lenses: core.kiwiVisionLensChoices.map(\.name),
            lineups: core.lineups.effective,
            newLineupGap: ShortcutGap(core.newLineupRefusal),
            unread: unread,
            dropsOpeners: dropsOpeners
        )
        var gestured = reference
        if gestures {
            let named = KeybindingCatalog.namedCommands(
                spaces: config.spaces,
                layerNames: layers.map(\.name),
                steps: [Int(config.settings.resizeStep)],
                lineups: core.lineups.effective.map(\.name),
                bindings: layers.flatMap(\.bindings)
            )
            gestured = ShortcutsReferenceBuilder.withGestures(
                reference,
                bindings: core.mouse.gestures.resolved,
                natural: { core.mouse.scroll.isNatural(for: $0) },
                isOff: core.opensOffKiwiHubSide,
                command: { run in named.first { $0.runs(run.lua) } }
            )
        }
        return withAppGlyphs(
            gestured,
            settings: config.settings,
            core: core
        )
    }

    /// Attaches app font glyphs to reference app shortcuts (#294).
    private static func withAppGlyphs(
        _ reference: ShortcutsReference,
        settings: TilingSettings,
        core: KiwiCore
    ) -> ShortcutsReference {
        let source = settings.kiwishelf.iconSource
        // Allocation early-out only — the authoritative gate
        // lives in the resolver; mapping through it with an
        // image source would just write nils.
        guard source == .appFont else { return reference }
        var out = reference
        out.apps = glyphed(reference.apps) {
            core.appFont.glyph(forAppName: $0, source: source)
        }
        return out
    }

    /// Each Apps row with the glyph `glyph` resolves for its app's
    /// name, never for a title naming the action (#3448).
    static func glyphed(
        _ rows: [ShortcutRow],
        glyph: (String) -> String?
    ) -> [ShortcutRow] {
        rows.map { row in
            var row = row
            row.glyph = glyph(row.appName ?? row.label)
            return row
        }
    }
}

/// The chords KiwiHub names, read from the live bindings.
extension JumpPanelController {
    /// Hands `model` what it shows of the current layer, once its
    /// `hold` is set.
    func readLayer(into model: JumpModel) {
        model.chords = liveChords()
        model.lastAppCombo = lastAppCombo(model)
        model.layerChords = core.keys.layerChords
    }

    /// The last-app opener: the chord that opened `model`, which may
    /// be one of several (#3964), else the live binding's (#3159,
    /// #3667).
    func lastAppCombo(_ model: JumpModel) -> KeyCombo? {
        model.hold.pressed
            ?? ShortcutsOpenBinding.combo(
                core: core,
                lua: KiwiHubSide.lastAppLua
            )
    }

    /// Each side's chord from the live bindings.
    func liveChords() -> [JumpScope: String] {
        Self.chords { [core] lua in
            ShortcutsOpenBinding.comboGlyphs(core: core, lua: lua)
        }
    }

    /// Each side's chord, read by `glyphs` from the live bindings
    /// for the Lua that side's own shortcut runs, so a rebind
    /// prints the key that now opens it (#2245).
    static func chords(
        glyphs: (String) -> String?
    ) -> [JumpScope: String] {
        var chords: [JumpScope: String] = [:]
        for scope in JumpScope.allCases {
            chords[scope] = glyphs(scope.lua)
        }
        return chords
    }
}
