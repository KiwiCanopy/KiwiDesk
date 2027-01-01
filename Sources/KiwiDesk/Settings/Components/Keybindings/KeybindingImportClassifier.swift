import Foundation
import KiwiDeskCore

/// Reclassifies `.custom` keybindings to `.navigation` or `.application`
/// via catalog matching (`KeybindingCatalog`, `recoverKeybindings`, #4).
enum KeybindingImportClassifier {
    /// What a Lua binding becomes whose action has a row already.
    enum SecondKeys {
        /// It stays the Lua binding it is, listed with its key (#4437).
        case listed
        /// It is filed too, for a caller that then leaves one key per
        /// action (`NavigationChords`).
        case filed
    }

    /// Reclassifies rows in config in-place, never `resize.step`: a
    /// magnitude baked into a stray row must not overwrite the setting
    /// (#58 review). `names` holds the Spaces and layers a row may name
    /// and `steps` the resize steps that have rows, `config`'s own by
    /// default; the row `open` is being typed in and stays as it is
    /// (#4518).
    static func classify(
        _ config: inout GuiConfig,
        secondKeys: SecondKeys = .listed,
        names: GuiConfig? = nil,
        steps: Set<CGFloat>? = nil,
        open: UUID? = nil
    ) {
        let navigation = navigationLabels(
            for: names ?? config,
            steps: steps ?? [config.settings.resizeStep]
        )
        // A key sequence's end keys are filed as its rows are (#1871).
        config.layers = config.layers.map { layer in
            let layer = layer.mappingActions { row in
                row.id == open
                    ? row : listingOtherSteps(row, navigation: navigation)
            }
            let unfiled = unfiled(
                in: layer,
                navigation: navigation,
                secondKeys: secondKeys,
                open: open
            )
            return layer.mappingActions { original in
                if original.id == open || unfiled.contains(original.id) {
                    return original
                }
                var row = original
                reclassify(&row, navigation: navigation)
                return row
            }
        }
    }

    /// A resize filed under its row while the step was another: no row
    /// draws it now, so it is a Lua binding again (#4456). One without a
    /// key runs nothing and is left alone.
    private static func listingOtherSteps(
        _ row: KeyBinding,
        navigation: [String: String]
    ) -> KeyBinding {
        guard row.kind == .navigation, !row.combo.isEmpty,
            KeybindingCatalog.isResize(row.lua), navigation[row.lua] == nil
        else { return row }
        var row = row
        row.kind = .custom
        return row
    }

    /// What an adoption classifies by, the button's and
    /// `adopt_config`'s alike (#4372): it leaves one key per action,
    /// so each second key is filed for the dedupe to report.
    static func classifyForAdoption(_ config: inout GuiConfig) {
        classify(&config, secondKeys: .filed)
    }

    /// The Lua bindings of `layer` whose action's one row draws another
    /// binding: one without a key (#4431), and one with a key where
    /// that row is taken (#4437).
    private static func unfiled(
        in layer: KeyLayer,
        navigation: [String: String],
        secondKeys: SecondKeys,
        open: UUID?
    ) -> Set<UUID> {
        // The row draws the first binding filed, with a key or not.
        var drawn = layer.pressBindings.filter { $0.kind == .navigation }
        var unfiled: Set<UUID> = []
        for original in layer.pressBindings
        where original.kind == .custom && original.id != open {
            var row = original
            reclassify(&row, navigation: navigation)
            guard sharesOneRow(row) else { continue }
            let holders = drawn.filter { drawsSame($0, row) }
            let stays =
                switch secondKeys {
                case .listed: !holders.isEmpty
                case .filed:
                    // The dedupe tells the spellings of a lens apart.
                    holders.contains {
                        !NavigationChords.sameAction($0, row)
                    }
                }
            if row.combo.isEmpty || stays {
                unfiled.insert(row.id)
            } else {
                drawn.append(row)
            }
        }
        return unfiled
    }

    /// Whether one row draws both, a lens in any spelling
    /// (`NavCommand.owns`).
    private static func drawsSame(_ a: KeyBinding, _ b: KeyBinding) -> Bool {
        if let lens = KeybindingCatalog.lensTarget(of: a.lua),
            let other = KeybindingCatalog.lensTarget(of: b.lua)
        {
            return AppWideSettings.sameLens(lens, other)
        }
        return NavigationChords.sameAction(a, b)
    }

    /// Whether `row`'s card draws one row for the action. Every other
    /// card draws a row per binding, the Pocket's apps too.
    private static func sharesOneRow(_ row: KeyBinding) -> Bool {
        row.kind == .navigation
            && PocketAppLuaArg.bundleID(of: row.lua) == nil
    }

    /// Maps Lua actions to labels (`stepFreeCommands`, #91, #221).
    private static func navigationLabels(
        for config: GuiConfig,
        steps: Set<CGFloat>
    ) -> [String: String] {
        var map: [String: String] = [:]
        let groups = KeybindingCatalog.navigationGroups(
            spaces: config.spaces
        )
        for group in groups {
            for command in group.commands {
                map[command.lua] = command.label
            }
        }
        for name in config.layers.map(\.name) {
            let command = KeybindingCatalog.switchLayerCommand(name)
            map[command.lua] = command.label
        }
        // A resize of another step has no row, so it stays Lua (#4456).
        for step in steps {
            for row in KeybindingCatalog.ResizeRow.allCases {
                let command = KeybindingCatalog.resizeRow(row, step: Int(step))
                map[command.lua] = command.label
            }
        }
        // Desktop rows are absent on purpose, matched by SHAPE in
        // `reclassify`: this map is built from the config, which
        // records no Desktops — a live list would strand a binding
        // naming a detached Desktop as raw Lua until the screen
        // came back. Step-free rows each need an entry or an
        // imported binding stays Custom (#91).
        for command in KeybindingCatalog.stepFreeCommands {
            map[command.lua] = command.label
        }
        return map
    }

    /// Reclassifies a single binding row.
    private static func reclassify(
        _ binding: inout KeyBinding,
        navigation: [String: String]
    ) {
        guard binding.kind == .custom else { return }
        // A lens toggle is matched by shape, as a Desktop row is:
        // the config records no lens a session defined; so is an
        // app's Pocket key (#2612 ▸ 6) and a lineup's (#3821).
        let lens = KeybindingCatalog.lensTarget(of: binding.lua)
            .map(KeybindingCatalog.toggleLens)
        let pocketApp = PocketAppLuaArg.bundleID(of: binding.lua)
            .map(KeybindingCatalog.pocketApp)
        let lineup = LineupLuaArg.target(of: binding.lua)
            .map { KeybindingCatalog.showLineup($0) }
        if let command = lens ?? pocketApp ?? lineup
            ?? KeybindingCatalog.desktopCommand(
                from: binding.lua
            )
        {
            binding.kind = .navigation
            binding.label = command.label
        } else if let label = navigation[binding.lua] {
            binding.kind = .navigation
            binding.label = label
        } else if let name = AppleShortcutAction.name(from: binding.lua) {
            // Kind and Lua agree after any load (#3526).
            binding.kind = .application
            binding.label = name
        } else if let bundleID = KeybindingCatalog.appBundleID(
            from: binding.lua
        ) {
            binding.kind = .application
            binding.label = KeybindingCatalog.displayName(
                forBundleID: bundleID
            )
        }
    }
}
