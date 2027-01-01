import Carbon.HIToolbox
import Foundation

/// A built-in KiwiHub key a binding stands in for, by the key it
/// mirrors (`kiwihub.set_key`'s first argument, #2600).
public enum KiwiHubKey: String, Sendable, CaseIterable, Equatable {
    case up
    case down
    case pageUp = "page_up"
    case pageDown = "page_down"
    case left
    case right
    /// ⌘↓ on the Spaces side: open the selected Space (#1229).
    case openSpace = "open_space"
    /// ⌘↑ there: back to the places.
    case leaveSpace = "leave_space"
    /// ⌘↩ there: pick the window up, or put it back.
    case pickUp = "pick_up"
    /// ⌃↩ there: drop, or move, and follow.
    case follow
    /// ⌃⌘↩ there: drop, or move, and show a lineup (#4472).
    case followLineup = "follow_lineup"
}

extension KiwiHubKey: APIChoiceType {}

/// Lua's alternatives to KiwiHub's navigation keys (`kiwihub.key`,
/// #2600): app-wide, since a key is the hand's and not the desk's.
/// One chord per built-in key, each the canonical
/// `KeyCombo.comboString()`; nil leaves only the built-in key.
public struct KiwiHubKeys: Sendable, Equatable, Codable {
    public var up: String?
    public var down: String?
    public var pageUp: String?
    public var pageDown: String?
    public var left: String?
    public var right: String?
    public var openSpace: String?
    public var leaveSpace: String?
    public var pickUp: String?
    public var follow: String?
    public var followLineup: String?

    private enum CodingKeys: String, CodingKey {
        case up, down, left, right, follow
        case pageUp = "page_up"
        case pageDown = "page_down"
        case openSpace = "open_space"
        case leaveSpace = "leave_space"
        case pickUp = "pick_up"
        case followLineup = "follow_lineup"
    }

    public init() {}

    private static func path(
        _ key: KiwiHubKey
    ) -> WritableKeyPath<KiwiHubKeys, String?> {
        switch key {
        case .up: return \.up
        case .down: return \.down
        case .pageUp: return \.pageUp
        case .pageDown: return \.pageDown
        case .left: return \.left
        case .right: return \.right
        case .openSpace: return \.openSpace
        case .leaveSpace: return \.leaveSpace
        case .pickUp: return \.pickUp
        case .follow: return \.follow
        case .followLineup: return \.followLineup
        }
    }

    public subscript(key: KiwiHubKey) -> String? {
        get { self[keyPath: Self.path(key)] }
        set { self[keyPath: Self.path(key)] = newValue }
    }

    /// The four that also scroll an open key sequence's panel
    /// (#3175): up, down, page up, page down; the rest cleared.
    public var sequenceScroll: KiwiHubKeys {
        var keys = KiwiHubKeys()
        for key in [KiwiHubKey.up, .down, .pageUp, .pageDown] {
            keys[key] = self[key]
        }
        return keys
    }

    /// The built-in key whose alternative `combo` is. A stored
    /// chord the verb would refuse — a file edited by hand — never
    /// answers.
    public func key(for combo: KeyCombo) -> KiwiHubKey? {
        KiwiHubKey.allCases.first { key in
            guard let stored = self[key].flatMap(KeyCombo.parse) else {
                return false
            }
            return stored == combo
                && KiwiHubKeyRefusal.ofChord(stored) == nil
        }
    }

    /// The stored alternatives KiwiHub has since taken for itself,
    /// which no longer answer (#3951, #4167).
    var taken: [(key: KiwiHubKey, chord: String)] {
        KiwiHubKey.allCases.compactMap { key in
            guard let chord = self[key],
                KeyCombo.parse(chord).map(KiwiHubKeyRefusal.actsOn) == true
            else { return nil }
            return (key, chord)
        }
    }
}

/// Why `kiwihub.set_key` refuses a chord (#2600). English, a CLI
/// contract (core-boundaries.md).
public enum KiwiHubKeyRefusal: Equatable, Sendable {
    /// No ⌃ or ⌘: the press would type into the search field,
    /// ⌥ included, which types a character.
    case typesIntoField
    /// The Hyper key, which the panel cannot read.
    case hyper
    /// A key the panel already answers whatever is held.
    case panelKey
    /// The alternative of another built-in key.
    case taken(KiwiHubKey)
    /// A modifier tap (#1872), which the panel's key events never
    /// carry.
    case modifierTap

    public var message: String {
        switch self {
        case .typesIntoField:
            return "a KiwiHub key needs ctrl or cmd"
        case .hyper:
            return "KiwiHub cannot read hyper"
        case .panelKey:
            return "KiwiHub already uses that key"
        case .taken(let other):
            return "already the key for \(other.rawValue)"
        case .modifierTap:
            return "a KiwiHub key cannot be a modifier tap"
        }
    }

    /// The refusal for `combo` as `key`'s alternative in `keys`,
    /// or nil where the panel can take it.
    public static func of(
        _ combo: KeyCombo,
        as key: KiwiHubKey,
        in keys: KiwiHubKeys
    ) -> KiwiHubKeyRefusal? {
        if let refusal = ofChord(combo) { return refusal }
        if let other = keys.key(for: combo), other != key {
            return .taken(other)
        }
        return nil
    }

    /// The refusal the chord earns on its own, whatever else is set.
    static func ofChord(_ combo: KeyCombo) -> KiwiHubKeyRefusal? {
        if combo.isTap { return .modifierTap }
        if combo.modifiers.contains(.hyper) { return .hyper }
        if combo.modifiers.isDisjoint(with: [.control, .command]) {
            return .typesIntoField
        }
        return panelKeeps(combo) ? .panelKey : nil
    }

    /// The keys the panel answers itself: ↩ Esc ⇥ and the arrows
    /// and page keys under any modifier, the ⌘ digits, and the ⌘
    /// chords it keeps (⌘S ⌘, ⌘W) or hands to the field's Edit menu;
    /// ⌘Q, ⌘H, ⌘M, ⌘D and ⌘⌫ under ⌘ alone. Matched by ANSI key
    /// code, as an alternative is; `KiwiHubKeyParityTests` holds it to the
    /// panel.
    /// The panel reads ⌘Q ⌘H ⌘W ⌘M by the typed letter (#3951), so
    /// on a layout that moves those letters the two name different keys.
    static func panelKeeps(_ combo: KeyCombo) -> Bool {
        let code = Int(combo.keyCode)
        if anyModifier.contains(code) { return true }
        guard combo.modifiers.contains(.command) else { return false }
        let row = KeypadKeys.rowTwin(of: combo.keyCode) ?? combo.keyCode
        let digit = KeypadKeys.digits.contains { $0.row == row }
        return digit || commandKeeps.contains(code) || actsOn(combo)
    }

    /// The chords earlier releases accepted until KiwiHub took them:
    /// ⌘Q and ⌘H for quit and hide (#3951), ⌘M for minimize (#4528),
    /// ⌘D and ⌘⌫ for a copied item (#4167).
    static func actsOn(_ combo: KeyCombo) -> Bool {
        combo.modifiers == .command
            && [
                kVK_ANSI_Q, kVK_ANSI_H, kVK_ANSI_M, kVK_ANSI_D,
                kVK_Delete,
            ].contains(Int(combo.keyCode))
    }

    private static let anyModifier: Set<Int> = [
        kVK_Return, kVK_ANSI_KeypadEnter, kVK_Escape, kVK_Tab,
        kVK_UpArrow, kVK_DownArrow, kVK_LeftArrow, kVK_RightArrow,
        kVK_PageUp, kVK_PageDown,
    ]

    private static let commandKeeps: Set<Int> = [
        kVK_ANSI_S, kVK_ANSI_Comma, kVK_ANSI_W, kVK_ANSI_A,
        kVK_ANSI_C, kVK_ANSI_V, kVK_ANSI_X, kVK_ANSI_Z,
    ]
}
