import KiwiDeskCore

/// The look picker's words (#3038, ui-designer consult 2026-11-26):
/// a card's line under its name, the key hint and what VoiceOver
/// hears.
@MainActor
enum LookPickerText {
    /// The panel's name: VoiceOver's, and the noun of the shortcut
    /// row "Show look picker".
    static var panelName: String {
        L("look_picker.panel.ax_label", "Look picker")
    }

    /// The line under a card's name: what the card cannot show, such as
    /// what ↩ does to the wallpaper. Empty for an unworn own look that
    /// sets none (#3966).
    static func subtitle(_ entry: LookPickerEntry, worn: Bool) -> String {
        var line = ""
        switch entry.kind {
        case .current:
            return L("look_picker.current", "Worn now · not saved")
        case .saved:
            if !worn, entry.setsWallpaper {
                return L("look_picker.sets_wallpaper", "Sets its wallpaper")
            }
        case .bundled:
            line = LookDescriptions.caption(for: entry.look.name) ?? ""
            if !worn, !line.isEmpty {
                // ↩ leaves it alone, though the look's picture fills
                // the screen (#3966).
                return L(
                    "look_picker.keeps_wallpaper",
                    "Keeps your wallpaper · %1$@",
                    line
                )
            }
        }
        guard worn else { return line }
        guard !line.isEmpty else {
            return L("look_picker.worn_alone", "Worn now")
        }
        return L("look_picker.worn", "Worn now · %1$@", line)
    }

    /// The key hint under the name.
    static func hint(
        _ entry: LookPickerEntry?,
        worn: Bool,
        naming: Bool
    ) -> String {
        if naming {
            return L("look_picker.hint.naming", "↩ Rename · Esc Keep name")
        }
        if entry?.kind == .current {
            return L(
                "look_picker.hint.current",
                "← → Browse · ⌘S Save · Esc Close"
            )
        }
        if worn {
            return L("look_picker.hint.worn", "← → Browse · Esc Close")
        }
        return L("look_picker.hint", "← → Browse · ↩ Wear · Esc Close")
    }

    /// "Name, line, 3 of 12", or "Name, 3 of 12" with no line.
    static func spoken(
        _ entry: LookPickerEntry,
        worn: Bool,
        position: Int,
        count: Int
    ) -> String {
        let line = subtitle(entry, worn: worn)
        guard !line.isEmpty else {
            return L(
                "look_picker.spoken_plain",
                "%1$@, %2$d of %3$d",
                name(entry),
                position,
                count
            )
        }
        return L(
            "look_picker.spoken",
            "%1$@, %2$@, %3$d of %4$d",
            name(entry),
            line,
            position,
            count
        )
    }

    /// The name drawn on a card: Current names itself.
    static func name(_ entry: LookPickerEntry) -> String {
        entry.kind == .current
            ? L("look_picker.current_name", "Current") : entry.look.name
    }

    /// The rename field's VoiceOver name, the Looks shelf's own
    /// rename prompt.
    static var nameField: String {
        L("looks.name_placeholder", "Look name")
    }

    /// The button's label (#3977).
    static var wearWithWallpaper: String {
        L("look_picker.wear_with_wallpaper", "Wear with Wallpaper")
    }

    static var replacesWallpaper: String {
        L("look_picker.replaces_wallpaper", "Replaces your wallpaper")
    }

    /// The card's action for VoiceOver. An action takes no hint, so its
    /// name says what happens to the wallpaper.
    static var wearAndReplace: String {
        L(
            "look_picker.wear_and_replace",
            "%1$@ · %2$@",
            wearWithWallpaper,
            replacesWallpaper
        )
    }

    /// The line under that button: the copy it saves or wears, or how
    /// the last press went.
    static func ownWallpaper(
        _ own: OwnWallpaperCopy,
        drawing: Bool,
        failure: String?
    ) -> String {
        if let failure { return failure }
        switch own {
        case .saves where drawing: return LookWallpaperDrawingCue.label
        case .saves(let name):
            return L("look_picker.own_saves", "Saves it as %1$@", name)
        case .wears(let copy):
            return L("look_picker.own_wears", "Wears %1$@", copy.name)
        case .worn(let copy):
            return L("look_picker.own_worn", "Worn as %1$@", copy.name)
        }
    }

    static func savedAs(_ name: String) -> String {
        L("look_picker.saved_as", "Saved as %1$@", name)
    }

    static func wearing(_ name: String) -> String {
        L("look_picker.wearing", "Wearing %1$@", name)
    }
}
