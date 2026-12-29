import Foundation

/// A page of the Settings window, as `open_settings` names it
/// (#4365). The GUI's destinations map onto it one to one.
public enum SettingsPage: String, CaseIterable, Sendable {
    case spaces
    case layoutDefaults = "layout_defaults"
    case screens
    case looks
    case gapsAndBorders = "gaps_and_borders"
    case bars
    case profiles
    case shortcuts
    case mouseAndTrackpad = "mouse_and_trackpad"
    case kiwiHub = "kiwihub"
    case appRules = "app_rules"
    case kiwiVision = "kiwivision"
    case ai
    case general
    case macChecklist = "mac_checklist"
}

/// Where a bar menu's Settings row lands (#1518). Core names the
/// place; the GUI maps it to a destination and the row to reveal,
/// the way the search lands (#96, #277).
public enum SettingsLanding: Equatable, Sendable {
    /// Bars & Pocket, on the KiwiShelf card.
    case shelf
    /// Looks & Animations.
    case looks
    /// Looks & Animations, with its Colors & glass section open
    /// (#2389).
    case colorsAndGlass
    /// Spaces, on this Space's card.
    case space(SpaceID)
    /// App Rules, on this app's row, by its lower-cased bundle id.
    case appRule(String)
    /// Layout Defaults, on this layout's tab (#2229).
    case layoutDefaults(LayoutMode)
    /// Profiles (#2309).
    case profiles
    /// KiwiVision (#2309).
    case kiwiVision
    /// KiwiVision with its add-lens popover open (#2359 ruling 4).
    case newLens
    /// Shortcuts, on its Pocket card (#2941).
    case pocketShortcuts
    /// The Pocket card's add row, "Give an app its own Pocket key…"
    /// (#2941).
    case pocketKeys
}

/// What a bar menu, or a Core pill naming a key, asks of the GUI
/// (#1518, #2612) — set at the GUI's
/// bootstrap, beside `uiBridge`. KiwiHub's View side (#2229, #2309)
/// is a GUI caller of the same doors, so a Settings landing has
/// one route.
public struct BarMenuHooks {
    /// Opens Settings on `landing`.
    public var openSettings: @MainActor (SettingsLanding) -> Void = {
        _ in
    }
    /// The Layout menu's Keep row: the status item's own save, so
    /// a failure is reported the one way it already is.
    public var keepLayout: @MainActor () -> Void = {}
    /// A Space chip's Delete of a profile Space (#1790): the GUI
    /// asks, and runs `confirmed` only on a yes. Core names the
    /// Space and the profile; the GUI words the question.
    public var confirmSpaceDelete:
        @MainActor (SpaceDeleteQuestion, @escaping @MainActor () -> Void)
            -> Void = { _, _ in }
    /// The chord of `bundleID`'s Pocket key row (#2612 ▸ 1): Core
    /// names the app, the GUI renders the key, drawn and spoken.
    public var pocketKeyChord: @MainActor (String) -> RenderedChord? = {
        _ in nil
    }

    /// The live chord of a Pocket verb an empty Pocket's peek
    /// names (#2941 ▸ 5), drawn and spoken; nil where none is bound.
    public var pocketVerbChord: @MainActor (PocketVerb) -> RenderedChord? =
        { _ in nil }

    /// The live chord of a bound menu verb (#2869 ▸ 2), read from
    /// the resolved active layer; nil where none is bound.
    public var menuChord: @MainActor (BarMenuVerb) -> KeyCombo? = { _ in
        nil
    }
    /// The active layout's base character for a key code, which a
    /// menu's key-equivalent column draws (`LayoutKeyGlyph`).
    public var layoutChar: (UInt32) -> String? = { _ in nil }

    /// The lineups an open Settings draft of the live profile holds:
    /// a kept temporary lineup takes a name free there too (#4234).
    public var draftLineups: @MainActor () -> [Lineup] = { [] }

    public init() {}
}

/// A bar menu row whose chord may show in the key-equivalent
/// column (#2869 ▸ 2): the GUI maps each to its catalog Lua body,
/// which a binding must match exactly.
public enum BarMenuVerb: CaseIterable, Sendable {
    /// Float Window / Tile Window ↔ `toggle_floating`.
    case toggleFloating
    /// Remove from Pocket ↔ `toggle_pocket_window`.
    case togglePocketWindow
}

/// A Pocket verb whose chord an empty Pocket's peek draws (#2941):
/// the GUI maps each to its catalog Lua body. Never `BarMenuVerb`,
/// whose cases are a menu's key-equivalent column (#2869).
public enum PocketVerb: CaseIterable, Sendable {
    /// `pocket`: Pocket or take out.
    case pocket
    /// `toggle_pocket_window`: Toggle Pocket.
    case togglePocketWindow
}

/// A chord as the GUI draws it and as VoiceOver says it (#2601).
public struct RenderedChord: Equatable, Sendable {
    public let drawn: String
    public let spoken: String

    public init(drawn: String, spoken: String) {
        self.drawn = drawn
        self.spoken = spoken
    }
}

/// What a profile Space's Delete asks (#1790): whether to remove
/// `space` from `profile`'s file as well.
public struct SpaceDeleteQuestion: Equatable, Sendable {
    public let space: SpaceID
    public let profile: String
    /// Whether the Space carries a pin, a role or per-Space
    /// settings the delete also removes — Settings' own delete
    /// says so in that case.
    public let carriesOverrides: Bool
}

extension KiwiCore {
    /// The bar menus' GUI hooks (#1518).
    public var barMenuHooks: BarMenuHooks {
        get { shelves.contextMenus.hooks }
        set { shelves.contextMenus.hooks = newValue }
    }
}
