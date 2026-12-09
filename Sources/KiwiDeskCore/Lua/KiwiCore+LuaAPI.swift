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
            for function in functions {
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
        registerUIAPI(on: lua)
        registerExecAPI(on: lua)
        installTypoGuards(on: lua)
    }

    /// UI-bridge verbs that cross Core → GUI (#330). A Lua-only
    /// one carries no dispatcher `CommandResponse` — it raises a
    /// `@MainActor` hook the app wires to a window — so, like
    /// `bind`/`on`, it lives outside `APIReference.commands` and is
    /// listed in `luaOnly` for `help()`. `kiwihub.show` is the
    /// dispatched one: it parses a side, so it answers, and the CLI
    /// reaches it (#2265). The VM never holds the UI ref.
    ///
    /// **The family is four hand-mirrored lists** — a
    /// `UIBridgeHooks` field, a `register` call here (or a
    /// namespace entry), an `APIReference.luaOnly` entry and the
    /// `AppDelegate` wiring — and a verb missing any one of them is
    /// a silent no-op rather than a build error. `UIBridgeParityTests`
    /// derives the roster from the struct's own fields and holds
    /// the other three against it (`parity-tests.md`: past two
    /// mirrors, ship the forget-proof test).
    private func registerUIAPI(on lua: LuaInterpreter) {
        lua.register("open_settings") { [weak self] _ in
            self?.uiBridge.onOpenSettings()
            return .value(.none)
        }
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
        lua.register(luaName, in: table) { [weak self] args in
            guard let self else { return .value(.none) }
            let values = args.map(\.jsonValue)
            let response = self.execute(command, args: values)
            if let error = response.error {
                let call = Self.loggedCall(command, values)
                self.onLog("\(call): \(error)")
                return .refused(error)
            }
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

    /// A failed Lua call for the log, with the values a script's
    /// loop passed, since a refusal does not repeat them (#3033).
    static func loggedCall(
        _ command: String,
        _ args: [JSONValue]
    ) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard !args.isEmpty,
            let data = try? encoder.encode(args),
            let text = String(data: data, encoding: .utf8)
        else { return command }
        return "\(command) \(text.prefix(200))"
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
/// line for the family rather than one block per verb. Each
/// verb raises its hook and returns nothing to Lua; the GUI
/// (`AppDelegate`) wires both, weakly, and each is a no-op
/// until wired.
///
/// **A field's name IS its verb name**, lower-snake with the
/// `on` dropped (`onOpenSettings` ↔ `open_settings`) and a leading
/// namespace read as its table (`onKiwihubShow` ↔ `kiwihub.show`),
/// which is what lets `UIBridgeParityTests` derive the roster by
/// reflection rather than re-listing it. `kiwihub.show` toggles a
/// panel side, while `open_settings` opens-or-raises a window.
public struct UIBridgeHooks {
    /// `KiwiDesk.open_settings()` (#678 item 18): the bindable
    /// "Open Settings" action, seeded on ⌃⌥, (#1381). Opens or
    /// raises, never toggles — a key that closed Settings
    /// would discard the draft state the save pill narrates.
    public var onOpenSettings: @MainActor () -> Void = {}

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

    public init() {}
}
