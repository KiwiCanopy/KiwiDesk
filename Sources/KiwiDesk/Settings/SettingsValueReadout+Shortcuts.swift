import KiwiDeskCore

/// Shortcuts area diff row generation (`GuiConfig`, `KeyLayer`, #23).
extension SettingsValueReadout {
    static func shortcutsRows(
        _ key: ShortcutsKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        let census = SettingKey.shortcuts(key)
        switch key {
        case .layers:
            return shortcutsLayerRows(census, old: old, new: new)
        case .layersIcon:
            return shortcutsIconRows(census, old: old, new: new)
        case .focusDir, .screenLast, .spaceStep, .spaceHistoryStep,
            .lineupStep, .showLineup, .newLineup,
            .spaceLast, .goToSpace, .swapDir, .screenMove,
            .moveWindowToTrack, .swapWithTrack, .moveToSpace,
            .moveToSpaceFollow, .focusDesktop, .moveToDesktop,
            .moveToDesktopFollow, .layoutCycle, .viewPicker,
            .desktopOverview, .clipboardHistory, .jumpToWindow,
            .jumpToLastApp,
            .growWidth, .shrinkWidth, .growHeight, .shrinkHeight, .resetSizes,
            .undoLayout, .redoLayout,
            .maximize, .maximizeHeight, .maximizeWidth,
            .toggleFloating, .toggleTiling, .toggleKiwiVision, .toggleLens,
            .toggleSpaceBar, .toggleAppBar,
            .toggleSticky, .pocket, .pocketWindow, .pocketList,
            .showShortcuts,
            .openSettings, .lookPicker, .switchToLayer, .openApplications,
            .pocketApps,
            .advanced, .`import`, .restoreDefaults:
            return []
        // App-wide, written at once, never in the draft (#1741).
        case .modeCue, .desktopCue, .hyperKey,
            .kiwiHubNavigationKeys, .kiwiHubSides, .modifierSides:
            return []
        // A layer's profiles are no config field: the checklist's own
        // rows carry them (`layerDiffRows`, #2022).
        case .layersReach:
            return []
        // The Step length slider's value (#3505), narrated in mm.
        case .scrollStepLength:
            return [
                .change(
                    census,
                    label: ScrollGestureWords.stepLength,
                    old: SettingsValueReadout.millimetres(
                        old.scrollGesture.stepLength
                    ),
                    new: SettingsValueReadout.millimetres(
                        new.scrollGesture.stepLength
                    )
                )
            ]
        case .scrollLongSwipes,
            .scrollNaturalTrackpad, .scrollNaturalMouse:
            return scrollGestureRows(key, old: old, new: new)
        case .gestureBindings:
            // The keys the base switch moved are its own row's
            // (#3444), as the layers' are.
            let old = old.onShortcutBase(new.shortcutBase)
            return gestureRows(
                old: old.gesture,
                new: new.gesture,
                shortcutBase: new.shortcutBase
            )
        case .shortcutBase:
            return [
                .change(
                    census,
                    label: ShortcutBaseWords.title,
                    old: ShortcutBaseWords.glyphs(old.shortcutBase),
                    new: ShortcutBaseWords.glyphs(new.shortcutBase)
                )
            ]
        case .spaceHistory:
            return [
                .change(
                    census,
                    label: SpaceHistoryWords.title,
                    old: SpaceHistoryWords.value(old.spaceHistory),
                    new: SpaceHistoryWords.value(new.spaceHistory)
                )
            ]
        case .focusWrap:
            return [
                .change(
                    census,
                    label: FocusWrapWords.title,
                    old: FocusWrapWords.value(old.focusWrap),
                    new: FocusWrapWords.value(new.focusWrap)
                )
            ]
        case .modeCycle:
            return [
                .change(
                    census,
                    label: LayoutCycleWords.title,
                    old: LayoutCycleWords.readout(old.modeCycle),
                    new: LayoutCycleWords.readout(new.modeCycle)
                )
            ]
        }
    }

    private static func shortcutsLayerRows(
        _ census: SettingKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        // The rows the base switch moved are narrated by its own
        // row (#2460): compare against the old draft switched the
        // same way, so only the user's other edits list here.
        var old = old
        if old.shortcutBase != new.shortcutBase {
            ShortcutBaseSwitch.apply(new.shortcutBase, to: &old)
        }
        let labels = shortcutsActionLabels(old: old, new: new)
        let oldByName = shortcutsLayersByName(old.layers)
        let newByName = shortcutsLayersByName(new.layers)
        let layerBase = L("diff.label.layer", "Layer")
        var rows: [SettingsDiffRow] = []
        for layer in new.layers {
            if let previous = oldByName[layer.name] {
                rows += shortcutsBindingRows(
                    census,
                    layer: layer,
                    old: previous.pressBindings,
                    labels: labels,
                    config: new
                )
                // A key sequence's Lua is empty, so it pairs by no
                // action: its layer's sequences narrate as one edit
                // (#1871).
                if previous.sequences != layer.sequences {
                    rows.append(
                        .note(
                            census,
                            instance: "sequences+" + layer.name,
                            label: instanceLabel(
                                L("diff.label.key_sequences", "Key sequences"),
                                layer.name
                            ),
                            note: editedNote
                        )
                    )
                }
            } else {
                var row = SettingsDiffRow.note(
                    census,
                    instance: "layer+" + layer.name,
                    label: instanceLabel(layerBase, layer.name),
                    note: addedNote
                )
                // The whole layer, its saved name resolved there.
                row.revert = .layer(stored: nil, page: layer.name)
                rows.append(row)
            }
        }
        for layer in old.layers
        where newByName[layer.name] == nil {
            var row = SettingsDiffRow.note(
                census,
                instance: "layer-" + layer.name,
                label: instanceLabel(layerBase, layer.name),
                note: removedNote
            )
            row.revert = .layer(stored: layer.name, page: nil)
            rows.append(row)
        }
        if rows.isEmpty, old.layers != new.layers {
            rows.append(
                .note(
                    census,
                    label: L("diff.label.layers", "Layers"),
                    note: editedNote
                )
            )
        }
        return rows
    }

    /// Generates per-binding diff rows for key layer
    /// (`KeyLayer`, `KeyBinding`).
    private static func shortcutsBindingRows(
        _ census: SettingKey,
        layer: KeyLayer,
        old: [KeyBinding],
        labels: [String: String],
        config: GuiConfig
    ) -> [SettingsDiffRow] {
        let (removed, added) = shortcutsUnmatched(
            old: old,
            new: layer.pressBindings
        )
        var additions = added
        var rows: [SettingsDiffRow] = []
        var unbound = -1
        for binding in removed {
            if let index = additions.firstIndex(where: {
                $0.lua == binding.lua
            }) {
                let successor = additions.remove(at: index)
                guard successor.combo != binding.combo else {
                    continue
                }
                rows.append(
                    shortcutsRow(
                        census,
                        layer: layer,
                        binding: successor,
                        instance: binding.combo + ">"
                            + successor.combo,
                        labels: labels,
                        config: config,
                        old: shortcutsCombo(binding.combo),
                        new: shortcutsCombo(successor.combo)
                    )
                )
            } else {
                unbound += 1
                rows.append(
                    shortcutsRow(
                        census,
                        layer: layer,
                        binding: binding,
                        instance: "-" + binding.combo
                            + "#\(unbound)",
                        labels: labels,
                        config: config,
                        old: shortcutsCombo(binding.combo),
                        new: unset
                    )
                )
            }
        }
        for (index, binding) in additions.enumerated() {
            rows.append(
                shortcutsRow(
                    census,
                    layer: layer,
                    binding: binding,
                    instance: "+" + binding.combo + "#\(index)",
                    labels: labels,
                    config: config,
                    old: unset,
                    new: shortcutsCombo(binding.combo)
                )
            )
        }
        return rows
    }

    private static func shortcutsRow(
        _ census: SettingKey,
        layer: KeyLayer,
        binding: KeyBinding,
        instance: String,
        labels: [String: String],
        config: GuiConfig,
        old: String,
        new: String
    ) -> SettingsDiffRow {
        let action = shortcutsBindingLabel(
            binding,
            labels: labels,
            config: config
        )
        let label =
            layer.isDefault
            ? action : instanceLabel(layer.name, action)
        var row = SettingsDiffRow.change(
            census,
            instance: layer.name + "/" + binding.lua + "/"
                + instance,
            label: label,
            old: old,
            new: new
        )
        row.subject = ReachSubject(
            family: .key,
            key: RuleReachTable<String>.keyID(
                layer: layer.name,
                lua: binding.lua
            )
        )
        row.revert = .binding(layer: layer.name, lua: binding.lua)
        return row
    }

    /// Computes unmatched binding pairs across old and new binding sets.
    private static func shortcutsUnmatched(
        old: [KeyBinding],
        new: [KeyBinding]
    ) -> ([KeyBinding], [KeyBinding]) {
        var remaining = new
        var removed: [KeyBinding] = []
        for binding in old {
            if let index = remaining.firstIndex(of: binding) {
                remaining.remove(at: index)
            } else {
                removed.append(binding)
            }
        }
        return (removed, remaining)
    }

    // MARK: - config.layers[].icon

    private static func shortcutsIconRows(
        _ census: SettingKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        let oldByName = shortcutsLayersByName(old.layers)
        var rows: [SettingsDiffRow] = []
        for layer in new.layers {
            guard let previous = oldByName[layer.name],
                previous.icon != layer.icon
            else { continue }
            rows.append(
                .change(
                    census,
                    instance: layer.name,
                    label: instanceLabel(
                        label(for: census),
                        layer.name
                    ),
                    old: previous.icon ?? unset,
                    new: layer.icon ?? unset
                )
            )
        }
        return rows
    }

    private static func shortcutsLayersByName(
        _ layers: [KeyLayer]
    ) -> [String: KeyLayer] {
        Dictionary(
            layers.map { ($0.name, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }
}
