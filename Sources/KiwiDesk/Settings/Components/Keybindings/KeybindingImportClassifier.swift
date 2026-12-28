import CoreGraphics
import KiwiDeskCore

/// Reclassifies `.custom` keybindings to `.navigation` or `.application`
/// via catalog matching (`KeybindingCatalog`, `recoverKeybindings`, #4).
enum KeybindingImportClassifier {
    /// Reclassifies custom rows in config in-place. Pass
    /// `recoverResizeStep` ONLY on an explicit import, where the
    /// pulled-in bindings are the source of truth — on a plain
    /// load-for-edit `resize.step` is already authoritative, and a
    /// magnitude baked into a stray row must not overwrite it
    /// (#58 review).
    static func classify(
        _ config: inout GuiConfig,
        recoverResizeStep: Bool = false
    ) {
        let navigation = navigationLabels(for: config)
        var recoveredStep: Int?
        // A key sequence's end keys are filed as its rows are (#1871).
        config.layers = config.layers.map { layer in
            let keyless = Set(
                layer.pressBindings.filter(\.combo.isEmpty).map(\.id)
            )
            return layer.mappingActions { original in
                var row = original
                if let step = reclassify(&row, navigation: navigation) {
                    recoveredStep = step
                }
                if keyless.contains(row.id), sharesOneRow(row) {
                    return original
                }
                return row
            }
        }
        if recoverResizeStep, let recoveredStep {
            config.settings.resizeStep = CGFloat(recoveredStep)
        }
    }

    /// Whether `row`'s card draws one row for the action, which may
    /// draw another binding: one without a key stays the Lua binding it
    /// was added as (#4431). Every other card draws a row per binding,
    /// the Pocket's apps too.
    private static func sharesOneRow(_ row: KeyBinding) -> Bool {
        row.kind == .navigation
            && PocketAppLuaArg.bundleID(of: row.lua) == nil
    }

    /// Maps Lua actions to labels (`stepFreeCommands`, #91, #221).
    private static func navigationLabels(
        for config: GuiConfig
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

    /// Reclassifies single binding row, returning recovered resize step (#58).
    @discardableResult
    private static func reclassify(
        _ binding: inout KeyBinding,
        navigation: [String: String]
    ) -> Int? {
        guard binding.kind == .custom else { return nil }
        if let shape = KeybindingCatalog.resizeShape(
            from: binding.lua
        ) {
            binding.kind = .navigation
            binding.label = shape.label
            return shape.step
        }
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
        return nil
    }
}
