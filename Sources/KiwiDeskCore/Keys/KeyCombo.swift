import Carbon.HIToolbox
import Foundation

/// Parsed keyboard shortcut representation ("ctrl+alt+r", "cmd+shift+left").
public struct KeyCombo: Hashable, Sendable {
    public let keyCode: UInt32
    public let modifiers: HotkeyModifiers

    public init(keyCode: UInt32, modifiers: HotkeyModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Parses combo string ("mod+mod+key") into `KeyCombo`.
    public static func parse(_ text: String) -> KeyCombo? {
        let parts = text.lowercased()
            .split(separator: "+")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        // A lone modifier, or one twice, is a tap (#1872).
        if let tap = parseTap(parts) { return tap }
        guard let keyName = parts.last, !keyName.isEmpty
        else { return nil }
        guard let keyCode = keyCodes[keyName] else {
            return nil
        }
        var modifiers: HotkeyModifiers = []
        var named: Set<ModifierKind?> = []
        for part in parts.dropLast() {
            guard let token = modifierToken(part) else { return nil }
            // One token per modifier: `lcmd+rcmd` or `cmd+rcmd`
            // names nothing a key press can be (#2601).
            guard named.insert(token.name).inserted else { return nil }
            modifiers.formUnion(token.bits)
        }
        // Hyper registers its row bare, so a side under it could
        // never be told (#2601).
        if modifiers.contains(.hyper), modifiers.isSided { return nil }
        return KeyCombo(
            keyCode: keyCode,
            modifiers: modifiers
        )
    }

    /// A modifier spelling's bits and the modifier it names — nil
    /// for Hyper — or nil for none. The name is the kind, never its
    /// string, which reflects on a hot path (#2783).
    private static func modifierToken(
        _ part: String
    ) -> (name: ModifierKind?, bits: HotkeyModifiers)? {
        if part == "hyper" { return (nil, .hyper) }
        if let kind = plainKinds[part] { return (kind, kind.plain) }
        guard let (kind, side) = sideTokens[part] else { return nil }
        return (kind, kind.plain.union(.side(side, of: kind)))
    }

    /// The unsided modifier spellings `parse` reads.
    public static var modifierWords: [String: ModifierKind] { plainKinds }

    static let plainKinds: [String: ModifierKind] = [
        "cmd": .command, "command": .command,
        "alt": .option, "opt": .option, "option": .option,
        "ctrl": .control, "control": .control,
        "shift": .shift,
    ]

    /// The side spellings (#2601 ▸ Ruling): the short names only.
    static let sideTokens: [String: (ModifierKind, ModifierSide)] = [
        "lcmd": (.command, .left), "rcmd": (.command, .right),
        "lopt": (.option, .left), "ropt": (.option, .right),
        "lalt": (.option, .left), "ralt": (.option, .right),
        "lshift": (.shift, .left), "rshift": (.shift, .right),
        "lctrl": (.control, .left), "rctrl": (.control, .right),
    ]

    /// The chord with its sides forgotten (#2601).
    public var unsided: KeyCombo {
        KeyCombo(keyCode: keyCode, modifiers: modifiers.unsided)
    }

    /// The chord Carbon registers: a Hyper combo is registered
    /// bare while the Hyper key is held (#1870), and a sided one
    /// either-side (#2601).
    public var registered: KeyCombo {
        KeyCombo(
            keyCode: keyCode,
            modifiers: modifiers.subtracting(.hyper).unsided
        )
    }

    /// Tests equivalence of two shortcut strings.
    public static func equivalent(
        _ lhs: String,
        _ rhs: String
    ) -> Bool {
        guard let left = parse(lhs), let right = parse(rhs)
        else { return lhs == rhs }
        return left == right
    }

    /// Formats key code and modifiers into a readable combo
    /// string (`"control+option+r"`; `parse` round-trips it).
    /// Carbon hotkeys cannot tell left from right modifiers, so
    /// the two sides are unified here; telling them apart takes a
    /// keyboard tap, which Accessibility alone allows (#2601).
    /// `hyper` (#1870) leads, as its glyph does.
    public static func comboString(
        keyCode: UInt32,
        command: Bool,
        option: Bool,
        control: Bool,
        shift: Bool,
        hyper: Bool = false
    ) -> String? {
        guard let key = keyName(for: keyCode) else { return nil }
        var parts: [String] = []
        if hyper { parts.append("hyper") }
        if control { parts.append("control") }
        if option { parts.append("option") }
        if shift { parts.append("shift") }
        if command { parts.append("command") }
        parts.append(key)
        return parts.joined(separator: "+")
    }

    /// Formats combo as canonical string (#4); a sided modifier
    /// takes its Lua token (`rcmd`, `lopt`, #2601), which `parse`
    /// round-trips.
    public func comboString() -> String? {
        if isTap { return tapString }
        guard modifiers.isSided else {
            return Self.comboString(
                keyCode: keyCode,
                command: modifiers.contains(.command),
                option: modifiers.contains(.option),
                control: modifiers.contains(.control),
                shift: modifiers.contains(.shift),
                hyper: modifiers.contains(.hyper)
            )
        }
        guard let key = Self.keyName(for: keyCode) else { return nil }
        var parts: [String] = []
        if modifiers.contains(.hyper) { parts.append("hyper") }
        let names: [(ModifierKind, String, String)] = [
            (.control, "control", "ctrl"), (.option, "option", "opt"),
            (.shift, "shift", "shift"), (.command, "command", "cmd"),
        ]
        for (kind, long, short) in names
        where modifiers.contains(kind.plain) {
            switch modifiers.side(of: kind) {
            case .left: parts.append("l" + short)
            case .right: parts.append("r" + short)
            case nil: parts.append(long)
            }
        }
        parts.append(key)
        return parts.joined(separator: "+")
    }

    /// Returns canonical display name for key code (`KeypadKeys`, #1074).
    public static func keyName(for code: UInt32) -> String? {
        if let row = KeypadKeys.rowTwin(of: code) {
            return keyName(for: row)
        }
        let overrides: [UInt32: String] = [
            36: "return", 51: "delete", 53: "escape",
            41: "semicolon", 43: "comma", 47: "period",
            44: "slash", 42: "backslash", 39: "quote",
            50: "grave", 27: "minus", 24: "equal",
            10: "section",
            30: "rightbracket", 33: "leftbracket",
        ].merging(KeypadKeys.displayOverrides) { local, _ in
            local
        }
        if let name = overrides[code] { return name }
        return keyCodes.first { $0.value == code }?.key
    }

    /// Name→code map — never read it as a key list: aliases
    /// collapse onto one code, so enumerating physical keys means
    /// de-duplicating by VALUE. Carries no order, row or width.
    public static let keyCodes: [String: UInt32] =
        mainBlockKeyCodes.merging(KeypadKeys.names) { main, _ in
            main
        }

    /// Main alphanumeric block key codes (`KeypadKeys`, #1074).
    private static let mainBlockKeyCodes: [String: UInt32] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5,
        "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
        "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22,
        "5": 23, "=": 24, "9": 25, "7": 26, "-": 27,
        "8": 28, "0": 29, "]": 30, "o": 31, "u": 32,
        "[": 33, "i": 34, "p": 35, "l": 37, "j": 38,
        "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43,
        "/": 44, "n": 45, "m": 46, ".": 47, "`": 50,
        "semicolon": 41, "comma": 43, "period": 47,
        "slash": 44, "backslash": 42, "quote": 39,
        "apostrophe": 39, "grave": 50, "backtick": 50,
        // ISO boards only. Bindable like any other key — the
        // preview draws it, and a key drawn as free that `parse`
        // cannot name is a key the user is invited to bind and
        // then cannot.
        "section": 10, "iso_section": 10,
        "minus": 27, "equal": 24, "leftbracket": 33,
        "rightbracket": 30,
        "return": 36, "enter": 36, "tab": 48, "space": 49,
        "delete": 51, "backspace": 51, "escape": 53,
        "esc": 53, "left": 123, "right": 124, "down": 125,
        "up": 126, "home": 115, "end": 119, "pageup": 116,
        "pagedown": 121,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118,
        "f5": 96, "f6": 97, "f7": 98, "f8": 100,
        "f9": 101, "f10": 109, "f11": 103, "f12": 111,
    ]
}
