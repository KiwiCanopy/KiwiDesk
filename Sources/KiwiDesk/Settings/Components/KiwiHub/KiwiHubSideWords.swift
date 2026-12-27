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

    /// Why the last side's box greys.
    static var minimum: String {
        L("kiwihub.sides.minimum", "KiwiHub needs at least one side.")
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
        L(
            "kiwihub.sides.shortcuts_link",
            "%1$@ ▸ %2$@ ▸ %3$@",
            SettingsDestination.shortcuts.title,
            SettingsCatalog.shortcuts.showHideKeys.text,
            SettingsCatalog.shortcuts.kiwiHubKeys.text
        )
    }

    /// Said of an off side's opener on the page that binds it.
    static func offIn(_ place: String) -> String {
        L("kiwihub.side_off", "Off in %1$@.", place)
    }

    /// The same sentence with its link's slot.
    static var offLink: String { offIn(CrossReferenceRow.linkSlot) }
}
