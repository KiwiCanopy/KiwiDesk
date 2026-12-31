import KiwiDeskCore

/// The Sides card's words (#4166).
@MainActor
enum KiwiHubSideWords {
    static var caption: String {
        L(
            "kiwihub.sides.caption",
            "⇥ steps through the sides in this order. A side that is "
                + "off leaves KiwiHub, and its shortcut goes back to "
                + "macOS and other apps."
        )
    }

    /// A row's spoken name: the side in its place, then its shortcut.
    static func row(_ placed: String, key: String) -> String {
        L("kiwihub.sides.ax.row", "%1$@, %2$@", placed, key)
    }

    /// Why a card about `side` greys while that side is off.
    static func turnOn(_ side: KiwiHubSide) -> String {
        L(
            "kiwihub.sides.off_reason",
            "Turn on the %1$@ side to use these settings.",
            side.title
        )
    }

    /// Why the last side's box greys.
    static var minimum: String {
        L("kiwihub.sides.minimum", "KiwiHub needs at least one side.")
    }

    /// The same while the clipboard history is on: it is a side, and
    /// it never counts as the last one (#4167).
    static var minimumBesideClipboard: String {
        L(
            "kiwihub.sides.minimum_beside_clipboard",
            "KiwiHub needs at least one side besides %1$@.",
            KiwiHubSide.clipboard.title
        )
    }

    /// The foot where `init.lua` owns every side but Clipboard.
    static var luaOwned: String {
        L(
            "kiwihub.sides.lua_owned",
            "Your configuration is written in init.lua, so set the order "
                + "and every side except %1$@ there.",
            KiwiHubSide.clipboard.title
        )
    }

    /// The last-app switcher leaves with the Windows side.
    static var lastAppOff: String {
        L(
            "kiwihub.sides.last_app_off",
            "“%1$@” is off too.",
            KeybindingCatalog.jumpToLastApp.resolvedLabel
        )
    }

    static var foot: String {
        L(
            "kiwihub.sides.shortcuts",
            "Change these shortcuts in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    /// Each segment as this locale renders it (localization-labels.md).
    static var footLink: String {
        shortcutsPath(SettingsCatalog.shortcuts.kiwiHubKeys.text)
    }

    /// Shortcuts ▸ Show & hide ▸ `heading`.
    static func shortcutsPath(_ heading: String) -> String {
        L(
            "kiwihub.sides.shortcuts_link",
            "%1$@ ▸ %2$@ ▸ %3$@",
            SettingsDestination.shortcuts.title,
            SettingsCatalog.shortcuts.showHideKeys.text,
            heading
        )
    }

    /// Said of an off side's opener on the page that binds it.
    static func offIn(_ place: String) -> String {
        L("kiwihub.side_off", "Off in %1$@.", place)
    }

    /// The same sentence with its link's slot.
    static var offLink: String { offIn(CrossReferenceRow.linkSlot) }
}
