import Foundation

extension JSONValue {
    /// Bridges command results back into Lua.
    var luaValue: LuaValue {
        switch self {
        case .null:
            return .none
        case .bool(let b):
            return .bool(b)
        case .number(let n):
            return .number(n)
        case .string(let s):
            return .string(s)
        case .array(let items):
            return .array(items.map(\.luaValue))
        case .object(let dict):
            return .table(dict.mapValues(\.luaValue))
        }
    }
}

/// Registers the KiwiDesk Lua API.
///
/// Main commands live on the global `KiwiDesk` table; layout
/// sub-APIs live on `stack`, `bsp`, `scroll`, and `grid`
/// tables.
extension KiwiCore {
    func registerLuaAPI(on lua: LuaInterpreter) {
        for entry in APIReference.commands {
            register(
                entry.command,
                as: entry.lua,
                in: "KiwiDesk",
                lua
            )
        }
        for (table, functions) in APIReference.namespaces {
            for function in functions
            where !APIReference.cliOnly.contains("\(table).\(function)") {
                register(
                    "\(table).\(function)",
                    as: function,
                    in: table,
                    lua
                )
            }
        }
        registerEventAPI(on: lua)
        registerKeybindingAPI(on: lua)
        registerExecAPI(on: lua)
        installTypoGuards(on: lua)
    }

    /// `KiwiDesk.bind`, `define_layer`, `define_sequence` and
    /// `switch_layer`.
    private func registerKeybindingAPI(
        on lua: LuaInterpreter
    ) {
        lua.register("bind") { [weak self] args in
            guard let self,
                let text = args.first?.stringValue,
                let combo = KeyCombo.parse(text),
                case .functionRef(let ref) =
                    args.dropFirst().first ?? .none
            else {
                return Self.refusal(
                    "bind",
                    "expected combo and function",
                    by: self
                )
            }
            // An optional third table says what the binding does
            // (#2544).
            var meta = KeyBindingMeta.none
            if case .table(let options)? = args.dropFirst(2).first {
                meta = KeyBindingMeta(options: options)
            }
            self.keys.bind(combo, ref: ref, meta: meta)
            return .value(.none)
        }
        lua.register("define_layer") { [weak self] args in
            guard let self,
                let name = args.first?.stringValue,
                case .table(let table) =
                    args.dropFirst().first ?? .none
            else {
                return Self.refusal(
                    "define_layer",
                    "expected name and table",
                    by: self
                )
            }
            var bindings: [KeyCombo: Int32] = [:]
            var meta: [KeyCombo: KeyBindingMeta] = [:]
            for (key, value) in table {
                // A value is the function, or `{ fn = …, desc = … }`
                // saying what it does (#2544).
                var entry = value
                if case .table(let options) = value {
                    entry = options["fn"] ?? .none
                    if let combo = KeyCombo.parse(key) {
                        meta[combo] = KeyBindingMeta(options: options)
                    }
                }
                guard let combo = KeyCombo.parse(key),
                    case .functionRef(let ref) = entry
                else {
                    self.onLog(
                        "define_layer('\(name)'): bad key "
                            + "'\(key)'"
                    )
                    continue
                }
                bindings[combo] = ref
            }
            let icon = Self.layerIcon(
                from: args.dropFirst(2).first
            )
            self.keys.defineLayer(
                name,
                bindings: bindings,
                icon: icon,
                meta: meta.filter { bindings[$0.key] != nil }
            )
            return .value(.none)
        }
        registerSequenceAPI(on: lua)
        lua.register("switch_layer") { [weak self] args in
            guard let name = args.first?.stringValue else {
                return Self.refusal(
                    "switch_layer",
                    "expected layer name",
                    by: self
                )
            }
            if let refused = self?.keys.switchLayer(name) {
                return Self.refusal("switch_layer", refused, by: self)
            }
            return .value(.none)
        }
    }

    /// Reads `{ icon = "..." }` from `define_layer`'s optional
    /// third argument.
    private static func layerIcon(
        from value: LuaValue?
    ) -> String? {
        guard case .table(let opts)? = value else {
            return nil
        }
        return opts["icon"]?.stringValue
    }

    private func register(
        _ command: String,
        as luaName: String,
        in table: String,
        _ lua: LuaInterpreter
    ) {
        lua.register(luaName, in: table) { [weak self, weak lua] args in
            guard let self else { return .value(.none) }
            let values = args.map(\.jsonValue)
            let outer = self.clipboard.luaOrigin
            self.clipboard.luaOrigin = lua?.origin ?? .callback
            defer { self.clipboard.luaOrigin = outer }
            let response = self.execute(command, args: values)
            // `execute` logged the failure (#4003).
            if let error = response.error { return .refused(error) }
            return .value(response.data?.luaValue ?? .none)
        }
    }

    /// A hand-registered verb's refusal (#3830): logged as
    /// `verb(): message`, returned to Lua as `nil, message`.
    static func refusal(
        _ verb: String,
        _ message: String,
        by core: KiwiCore?
    ) -> LuaReturn {
        core?.onLog("\(verb)(): \(message)")
        return .refused(message)
    }

    /// `KiwiDesk.on(event, callback)`.
    private func registerEventAPI(on lua: LuaInterpreter) {
        lua.register("on") { [weak self] args in
            guard let self,
                let name = args.first?.stringValue,
                let event = KiwiNotification(rawValue: name),
                case .functionRef(let ref) =
                    args.dropFirst().first ?? .none
            else {
                return Self.refusal(
                    "on",
                    "expected event name and function",
                    by: self
                )
            }
            self.bus.on(event, ref: ref)
            return .value(.none)
        }
    }
}

/// The UI-bridge verbs' `@MainActor` GUI hooks, bundled (the
/// `OpenOrFocusSeams` shape) so `KiwiCore.swift` carries one
/// line for the family rather than one block per verb. Each verb
/// is dispatched, so the CLI and the socket reach it (#2265,
/// #4184): its arm raises the hook. The GUI (`AppDelegate`) wires
/// every hook, weakly, and each is a no-op until wired; the VM
/// never holds the UI ref.
///
/// **The family is three hand-mirrored lists** — a field here, a
/// dispatched record and the `AppDelegate` wiring — and a verb
/// missing one is a silent no-op rather than a build error.
/// `UIBridgeParityTests` derives the roster from these fields and
/// holds the other lists, and a raise in Core, against it.
///
/// **A field's name IS its verb name**, lower-snake with the
/// `on` dropped (`onOpenSettings` ↔ `open_settings`) and a leading
/// namespace read as its table (`onKiwihubShow` ↔ `kiwihub.show`)
/// unless the flat name is itself a verb (`onQuitApp` ↔ `quit_app`),
/// which is what lets `UIBridgeParityTests` derive the roster by
/// reflection rather than re-listing it. `kiwihub.show` toggles a
/// panel side, while `open_settings` opens-or-raises a window.
public struct UIBridgeHooks {
    /// `open_settings [page]` (#678 item 18, #4365): the bindable
    /// "Open Settings" action, seeded on ⌃⌥, (#1381). Opens or
    /// raises, never toggles — a key that closed Settings
    /// would discard the draft state the save pill narrates.
    /// False for a page the open window hides.
    public var onOpenSettings: @MainActor (SettingsPage?) -> Bool = {
        _ in true
    }

    /// `open_config_issues` (#4365): the Config Issues window, which
    /// says so where there are none.
    public var onOpenConfigIssues: @MainActor () -> Void = {}

    /// `open_tour` (#4365): the setup tour, as the replay row opens it.
    public var onOpenTour: @MainActor () -> Void = {}

    /// `report_problem` (#4365): opens the prefilled form in the
    /// browser, attaching no log.
    public var onReportProblem: @MainActor (URL) -> Void = { _ in }

    /// `quit_app` (#4365): whether a quit would ask about unsaved
    /// edits. Unwired, it refuses.
    public var onQuitApp: @MainActor () -> QuitAnswer = { .unavailable }

    /// `kiwihub.show(side)` (#2265): opens KiwiHub on `side`,
    /// switches it there, or closes it when that side is up.
    public var onKiwihubShow: @MainActor (KiwiHubSide) -> Void = {
        _ in
    }

    /// `kiwihub.show_last_app()` (#3135): opens the window switcher
    /// with its app strip on the app of the window used last, or
    /// steps the strip to the next app when that side is up.
    public var onKiwihubShowLastApp: @MainActor () -> Void = {}

    /// `look.show_picker()` (#3038): opens the look picker on the
    /// focused screen, or closes it while it is up.
    public var onLookShowPicker: @MainActor () -> Void = {}

    /// `open_whats_new [version]` (#4185): opens What's New on the
    /// release named, or the running one. Unwired, it refuses.
    public var onOpenWhatsNew: @MainActor (String?) -> WhatsNewAnswer = {
        _ in .unavailable
    }

    /// `check_for_updates` (#4185): the menu's own check. Unwired,
    /// it refuses.
    public var onCheckForUpdates: @MainActor () -> UpdateCheckAnswer = {
        .unavailable
    }

    /// `set_app_appearance` (#4366): stores the choice and shows it.
    public var onSetAppAppearance: @MainActor (AppearanceChoice) -> Void = {
        _ in
    }

    /// `set_install_updates_automatically` (#4366): the update
    /// channel's own switch. Unwired, it refuses.
    public var onSetInstallUpdatesAutomatically:
        @MainActor (Bool) -> AutoInstallAnswer = { _ in .unavailable }

    public init() {}
}
