/// Search index alternate vocabulary mapping (spec 11a). English
/// match-only, never displayed. Sparse by design: a synonym earns
/// its row by naming a REAL alternate vocabulary (another
/// platform's term, a retired noun), never by restating the label.
enum SettingsSearchSynonyms {
    /// Synonym terms for unmodeled catalog items (#1019,
    /// `SettingsSearchIndexTests`).
    static func catalogTerms(for id: String) -> [String] {
        if id == SettingsCatalog.macChecklist.guideLink.id {
            return ["help", "docs", "documentation", "manual"]
        }
        // The macOS Desktops section's two names are the whole
        // search surface for their families (#2655), so the
        // vocabulary a user arrives with has to reach them: Apple
        // names the container "Mission Control", and the retired
        // nouns are what other tilers call a Desktop.
        if id == SettingsCatalog.shortcuts.desktopsSection.id
            || id
                == SettingsCatalog.shortcuts.desktopMoves.control.id
        {
            return [
                "mission control", "workspace", "virtual desktop",
            ]
        }
        // The drawer's retired title (#2737), which a user who
        // learned it still types; "Advanced" now names a root.
        if id == SettingsCatalog.general.generalAdvanced.control.id {
            return ["advanced"]
        }
        // The support strip's links (#4152): the words a user
        // arrives with for a tour, the notes and About.
        let general = SettingsCatalog.general
        if id == general.tour.id {
            return [
                "tour", "welcome", "introduction", "tutorial",
                "walkthrough", "onboarding", "getting started",
            ]
        }
        if id == general.whatsNew.id {
            return [
                "release notes", "changelog", "changes",
                "new features", "highlights",
            ]
        }
        if id == general.about.id {
            return [
                "version", "check for updates", "update",
                "licence", "license", "credits",
            ]
        }
        // The retired title of its Fill and glass rows (#4152).
        if id == SettingsCatalog.colors.colorsAndGlass.id {
            return ["finish"]
        }
        // The side's retired names (#4527).
        if id == SettingsCatalog.kiwiHub.overview.id {
            return ["desktops", "desktop overview"]
        }
        // What other systems call the feature (#4528).
        if id == SettingsCatalog.kiwiHub.spaceOverview.id {
            return ["expose", "exposé", "window pictures", "thumbnails"]
        }
        // What other apps call the feature (#4167).
        if id == SettingsCatalog.kiwiHub.clipboardHistory.id {
            return [
                "clipboard manager", "pasteboard", "copy", "paste", "clips",
            ]
        }
        // The card's retired title (#3688).
        if id == SettingsCatalog.screens.orphanPins.id {
            return ["disconnected"]
        }
        return []
    }

    /// Alternate vocabulary for a destination's TITLE, which a
    /// query otherwise reaches by its label alone. The Screens
    /// page answers to the two nouns `screen` retired (#865).
    static func destinationTerms(
        for destination: SettingsDestination
    ) -> [String] {
        switch destination {
        case .screens: return ["monitors", "displays"]
        // The title is just "AI" (#1685), so the app names and
        // the protocol a user arrives with reach the page.
        case .ai:
            return [
                "mcp", "model context protocol", "claude",
                "cursor", "codex", "assistant", "llm",
            ]
        // A brand word (#2103): the effect's own words reach it;
        // never "zen" (ruling 5).
        case .kiwiVision:
            return ["dim", "blur", "haze", "focus"]
        // The retired page's title (#2389), which a user who
        // learned it still types.
        case .looks: return ["advanced colors", "advanced colours"]
        case .mouseTrackpad: return ["gestures"]
        // What other apps call the two pages (#4389); "virtual
        // desktop" is a macOS Desktop's, above.
        case .shortcuts: return ["hotkey", "keybinding", "keyboard"]
        case .spaces: return ["workspace"]
        // A brand word: what its sides were called before it.
        case .kiwiHub: return ["window switcher", "overview"]
        // "KiwiShelf" until #3608; the shelf keeps the name inside.
        case .bars: return ["kiwishelf"]
        default: return []
        }
    }

    /// Alternate vocabulary terms for census setting keys.
    static func terms(for key: SettingKey) -> [String] {
        switch key {
        // The row's label moved from "Space" to "Opens in" in
        // #1022, so the two nouns a user arrives with — the one it
        // used to be called, and the relation's retired verb —
        // are the alternate vocabulary that has to reach it.
        case .appRules(.appRules):
            return ["space", "pin"]
        // The rows were "Columns" and "Rows" until #2541 made them
        // a limit.
        // The ruling spelled it "Centre" (#3062); the English is
        // American, so the other spelling still finds the row.
        case .behaviour(.maximizeAnchor):
            return ["centre", "center", "anchor"]
        // A shipped look's tile names these items for the copy
        // they save; the census labels them by a saved look's tile.
        case .colours(.lookChooseWallpaper):
            return ["copy with wallpaper"]
        case .colours(.lookUseCurrentWallpaper):
            return ["copy with current wallpaper"]
        case .spaceOverview(.windowPreviews):
            return [
                "screen recording", "permission", "thumbnails", "pictures",
            ]
        case .clipboard(.recordRemoteCopies):
            return ["universal clipboard", "iphone", "handoff"]
        case .clipboard(.clear):
            return ["delete", "erase"]
        case .layout(.gridColumns):
            return ["columns"]
        case .layout(.gridRows):
            return ["rows"]
        case .shortcuts(.scrollNaturalTrackpad),
            .shortcuts(.scrollNaturalMouse):
            // The rows are labelled by their input; the setting's
            // own name is Apple's.
            return [
                "natural", "natural scrolling", "reverse", "invert",
                "direction",
            ]
        // The row replaced each layout's own "Wrap focus" (#2493),
        // so a search from those pages still reaches it; it governs
        // the swap keys too (#3755).
        case .shortcuts(.focusWrap):
            return [
                "loop", "edge", "next screen", "monitor",
                "scrolling", "monocle", "track", "wrap focus",
                "swap", "move",
            ]
        // The words a user splitting a screen arrives with (#3616).
        case .screens(.displayAreas):
            return ["split", "area", "areas", "divide"]
        // "Monitor fingerprints" until #865 retired the noun.
        case .screens(.fingerprints):
            return ["monitor fingerprints", "display fingerprints"]
        // The footer's "Report a problem" takes no search entry
        // (#3214), so the words for it reach the log it asks for.
        case .general(.advancedExportLog):
            return ["report", "bug", "problem", "issue", "feedback"]
        case .gaps(.outer): return ["margin", "padding"]
        case .gaps(.inner): return ["padding", "spacing"]
        case .borders(.borderEnabled):
            return ["outline", "focus ring", "highlight"]
        case .borders(.borderFocusedColor):
            return ["outline", "focus ring"]
        case .borders(.dragGhostEnabled): return ["ghost"]
        case .borders(.borderGlow):
            return ["neon", "shadow"]
        case .kiwishelf(.thickness):
            return ["height", "size"]
        case .kiwishelf(.glyphSizeAuto), .kiwishelf(.glyphSize):
            return ["icon size", "item size", "padding"]
        case .kiwishelf(.minimum):
            return ["share", "split", "divider"]
        case .kiwishelf(.menuBarIcon):
            return ["status item", "status bar", "menu extra"]
        case .kiwishelf(.pocketDragReveal):
            return ["drag", "drop", "drop target"]
        // "Glyphs" and "System default" were the two options'
        // labels until #1690; `app_font` is the value Lua writes.
        case .kiwishelf(.iconSource):
            return ["icon", "glyph", "system default", "app font"]
        case .colours(.borderSheen):
            return ["gloss", "shine", "gradient", "highlight", "shade"]
        case .colours(.spaceTransition):
            return ["slide", "transition", "space change", "cue"]
        case .colours(.spaceScrollTransition):
            return ["scroll", "gesture", "swipe", "slide", "transition"]
        // The preset took over every length's row (#3238).
        case .colours(.animationSpeed):
            return [
                "speed", "pace", "duration", "slow", "fast",
                "reduce motion", "slide speed", "fade speed",
            ]
        case .colours(.liquidGlassMaster):
            return ["glass", "translucent", "transparency"]
        // Each well is labelled by its group (#2389), so the
        // words drawn beside it still reach it.
        case .colours(.accentPaint), .colours(.secondAccentPaint):
            return ["ticked rows", "recolor", "retint"]
        case .colours(.animationsMaster):
            return ["motion", "movement"]
        // Speed is the word people reach for; duration is what
        // the setting stores (#1020).
        case .colours(.paletteSave):
            return ["theme", "color scheme"]
        case .colours(.lookSave):
            return ["theme", "design", "skin"]
        case .colours(.lookBrowse), .colours(.lookShare):
            return ["gallery", "community"]
        case .general(.language):
            return ["locale", "translation"]
        case .general(.appearance):
            return ["dark mode", "light mode", "theme"]
        case .general(.startAtLogin):
            return ["login item", "autostart", "launch"]
        case .general(.syncFolder):
            return ["icloud", "dropbox", "folder"]
        case .general(.installUpdatesAutomatically):
            return ["auto update", "automatic updates", "sparkle"]
        case .shortcuts(.pocket):
            // The competitors' words (#2446 design preview).
            return ["scratchpad", "summon", "hotkey window", "stash"]
        case .shortcuts(.toggleSticky):
            // The SHORTCUTS carry "pin", not the appearance rows
            // (owner 2026-08-26): someone typing it wants to pin
            // a window, not style the mark that says one is
            // pinned.
            return [
                "pin", "pinned", "always on top", "all desktops",
            ]
        case .shortcuts(.restoreDefaults):
            return [
                "reset", "reset shortcuts", "factory",
                "original shortcuts", "stock shortcuts",
            ]
        // The tilers' name for it (#1869).
        case .behaviour(.mouseHoverFocus):
            return ["focus follows mouse", "hover focus"]
        case .behaviour(.minWindowSize):
            return ["minimum size"]
        // The label says "one window"; "single" is the other
        // word for it, and "alone" is the wire's (#1389).
        case .layout(.stackFillWhenAlone):
            return ["single window", "alone"]
        case .layout(.scrollingFillWhenAlone):
            return ["one window", "single window", "alone", "stretch"]
        case .layout(.scrollingSharedTracks):
            return ["tracks", "stack in a column", "several windows"]
        // The count stepper beneath this row is drawn under
        // Percent only, so it is not a hit of its own: its label
        // and the tiler nouns a user brings for it ride this row
        // (#1382).
        case .layout(.scrollingSlotSizeUnit):
            return ["columns", "rows", "windows on screen", "thirds"]
        // The checklist rows quote Apple's labels; these are the
        // words a user types before they know the label (#1365).
        case .macChecklist(.rearrangeSpaces):
            return ["mission control", "desktop order", "mru"]
        case .macChecklist(.stageManager):
            return ["stage manager"]
        case .macChecklist(.edgeTiling):
            return ["snap", "window tiling", "drag to edge"]
        case .macChecklist(.doubleClickTitle):
            return ["zoom", "double click", "title bar"]
        case .macChecklist(.habitHide):
            return ["hide", "minimize", "minimise", "yellow button"]
        case .macChecklist(.habitBigWindows):
            return [
                "maximize", "maximise", "green button",
                "full screen",
            ]
        case .macChecklist(.habitDock):
            return ["dock", "auto-hide dock"]
        default: return []
        }
    }
}
