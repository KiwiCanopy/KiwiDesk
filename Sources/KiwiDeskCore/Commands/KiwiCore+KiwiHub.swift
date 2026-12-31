import Foundation

/// KiwiHub's sides: the window switcher, the shortcuts panel and
/// the view picker in the order of their keys J K L (#2246, #2265,
/// #2309), then the Spaces side (#1229) and the clipboard
/// history (#4167). The order is the switch's and ⇥'s.
public enum KiwiHubSide: String, Sendable, CaseIterable, Equatable {
    case windows
    case shortcuts
    case view
    case spaces
    case clipboard

    /// The side a verb or a stored file names: the one way from a
    /// name to a side.
    init?(named name: String) {
        guard let side = Self.allCases.first(where: { $0.rawValue == name })
        else { return nil }
        self = side
    }

    /// Sides under a name they no longer answer to, for the refusal
    /// alone: `init?(named:)` never reads it, or it is an alias.
    private static let renamed = ["desktops": KiwiHubSide.spaces]

    /// Why `name` opens no side: the new name of a renamed one, else
    /// the names there are.
    static func refusal(of name: String?) -> CommandResponse {
        guard let name, let side = renamed[name] else {
            return .expected(KiwiHubSide.self)
        }
        return .fail(
            "\"\(name)\" was renamed; use \"\(side.rawValue)\""
        )
    }

    /// The Lua a binding runs to open this side — the one spelling
    /// the seed, the Settings rows and the panel's chord labels
    /// share.
    public var lua: String { "kiwihub.show(\"\(rawValue)\")" }

    /// The Lua the window switcher's last-app opener runs (#3135),
    /// the one spelling its seed and its Settings row share.
    public static let lastAppLua = "kiwihub.show_last_app()"
}

extension KiwiHubSide: APIChoiceType {}

extension KiwiHubSide {
    /// The identifier `JumpPanelController.makePanel` stamps on
    /// KiwiHub's window, read by `EventLoop.ownKeyWindowReading`
    /// (#1229). Unstamped, KiwiHub holds every tap; stamped on a
    /// grown peek, a side's tap would pass there.
    public static let panelIdentifier = "kiwidesk.kiwihub"

    /// The side a binding running `lua` opens: the action is the
    /// side's own Lua, the spelling the panel's chord labels match.
    public init?(boundLua lua: String) {
        guard let side = Self.allCases.first(where: { $0.lua == lua })
        else { return nil }
        self = side
    }

    /// The side a binding running `lua` lands on, the last-app opener
    /// counted, which draws the Windows side (#4166).
    init?(openedBy lua: String) {
        if lua == Self.lastAppLua {
            self = .windows
        } else {
            self.init(boundLua: lua)
        }
    }
}

/// KiwiHub's window, telling Core the side it shows, which
/// `ModifierTapHold` reads with the own key window (#3761).
@MainActor
public protocol KiwiHubSideReporting: AnyObject {
    var kiwiHubSide: KiwiHubSide? { get }
    /// The app strip's back key while its side shows (#3136).
    var kiwiHubBack: KeyCombo? { get }
}

extension KiwiCore {
    /// KiwiHub switched sides while key: the own key window's
    /// reading is taken again, as a key change takes it (#3761).
    public func kiwiHubSideDidChange() {
        ownKeyWindowDidChange()
    }
}

extension KiwiCore {
    /// The `kiwihub.*` verbs (#2265). `show` opens KiwiHub on a
    /// side, switches it there, or closes it when that side is
    /// up; the GUI answers through `uiBridge`. `set_key` sets a
    /// navigation key's alternative (#2600), the running value as
    /// every app-wide verb (#1741), which the panel reads at each
    /// press. No window moves, so no retile.
    func kiwiHubCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "kiwihub.show":
            let raw = args.first?.stringValue
            guard let side = raw.flatMap(KiwiHubSide.init(named:))
            else { return KiwiHubSide.refusal(of: raw) }
            return showKiwiHub(side)
        case "kiwihub.show_last_app":
            // The app strip's opener (#3135).
            return showKiwiHubLastApp()
        case "kiwihub.set_key":
            return setKiwiHubKey(args)
        case "kiwihub.set_side":
            return setKiwiHubSide(args)
        case "kiwihub.set_side_order":
            return setKiwiHubSideOrder(args)
        case "kiwihub.set_space_parts":
            return setKiwiHubSpaceParts(args)
        case "kiwihub.set_window_rule":
            return setKiwiHubWindowRule(args)
        case "kiwihub.remove_window_rule":
            return removeKiwiHubWindowRule(args)
        case "kiwihub.set_extra_window_rule":
            return setKiwiHubExtraWindowRule(args)
        default:
            return .fail("unknown command: \(command)")
        }
    }
}

extension KiwiCore {
    /// `kiwihub.set_key(key, combo)`: a missing or empty combo
    /// clears the alternative; one the panel cannot take is
    /// refused with its reason.
    fileprivate func setKiwiHubKey(_ args: [JSONValue]) -> CommandResponse {
        guard let raw = args.first?.stringValue,
            let key = KiwiHubKey(rawValue: raw)
        else { return CommandResponse.expected(KiwiHubKey.self) }
        let text = args.dropFirst().first?.stringValue ?? ""
        guard !text.isEmpty else {
            setAppWide(persisting: false) { $0.kiwiHubKeys[key] = nil }
            return .ok()
        }
        guard let combo = KeyCombo.parse(text),
            let canonical = combo.comboString()
        else { return .fail("expected a key combo, e.g. ctrl+n") }
        if let refusal = KiwiHubKeyRefusal.of(
            combo,
            as: key,
            in: appWide.kiwiHubKeys
        ) {
            // A key a later KiwiDesk took for itself would stop
            // answering without a word (#3951).
            if refusal == .panelKey, KiwiHubKeyRefusal.actsOn(combo) {
                recordLoadIssue(
                    .kiwiHubKeyTaken(chord: canonical, key: key.rawValue)
                )
            }
            return .fail(refusal.message)
        }
        setAppWide(persisting: false) {
            $0.kiwiHubKeys[key] = canonical
        }
        return .ok()
    }
}
