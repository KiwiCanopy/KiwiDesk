import CoreGraphics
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
        /// action (`NavigationChords`); the rows of these ids stay Lua
        /// bindings.
        case filed(except: Set<UUID>)
    }

    /// Reclassifies custom rows in config in-place. Pass
    /// `recoverResizeStep` ONLY on an explicit import, where the
    /// pulled-in bindings are the source of truth — on a plain
    /// load-for-edit `resize.step` is already authoritative, and a
    /// magnitude baked into a stray row must not overwrite it
    /// (#58 review). `names` holds the Spaces and layers a row may
    /// name, `config`'s own by default, and the row `open` is being
    /// typed in and stays as it is (#4518).
    static func classify(
        _ config: inout GuiConfig,
        recoverResizeStep: Bool = false,
        secondKeys: SecondKeys = .listed,
        names: GuiConfig? = nil,
        open: UUID? = nil
    ) {
        let navigation = navigationLabels(for: names ?? config)
        var recoveredStep: Int?
        // A key sequence's end keys are filed as its rows are (#1871).
        config.layers = config.layers.map { layer in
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
                let step = reclassify(&row, navigation: navigation)
                if let step { recoveredStep = step }
                return row
            }
        }
        if recoverResizeStep, let recoveredStep {
            config.settings.resizeStep = CGFloat(recoveredStep)
        }
    }

    /// What an adoption classifies by, the button's and
    /// `adopt_config`'s alike (#4372): it leaves one key per action,
    /// so each second key is filed for the dedupe to report.
    static func classifyForAdoption(_ config: inout GuiConfig) {
        classify(&config, secondKeys: .filed(except: []))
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
                case .filed(let except):
                    // The dedupe tells the spellings of a lens apart.
                    except.contains(row.id)
                        || holders.contains {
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
