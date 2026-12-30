extension LayerRowWriterCensusTests {
    /// File → (writable `[KeyBinding]` holders, why it holds the rule).
    static let holders: [String: (Int, String)] = [
        "KiwiDesk/Settings/Components/Keybindings/KeybindingNavRow.swift":
            (
                2,
                "a catalog row: appends only when its action has no"
                    + " navigation row; held as a value and taken at"
                    + " init (#2783)"
            ),
        "KiwiDesk/Settings/Components/Keybindings/Recorder/"
            + "RecorderCoordinator.swift":
            (1, "the recorder's Replace: removes a combo from its holder"),
        "KiwiDesk/Settings/Components/Lua/AdvancedLuaGroup.swift":
            (
                1,
                "custom rows, which are no navigation action"
            ),
        "KiwiDesk/Settings/Components/Keybindings/KeybindingAppGroup.swift":
            (1, "application rows, which are no navigation action"),
        "KiwiDeskCore/Keys/KeybindingMerge.swift":
            (1, "the import merge; its caller takes the dedupe"),
        "KiwiDesk/Settings/Sections/ShortcutsSection.swift":
            (1, "the layer's rows handed down, written back whole"),
        "KiwiDesk/Settings/Components/Simple/SimpleShortcutCards.swift":
            (1, "Simple's default layer, handed down to its rows"),
        "KiwiDesk/Settings/Components/Keybindings/KeybindingGroups.swift":
            (6, "catalog groups: hand the holder to their rows"),
        "KiwiDesk/Settings/Components/Keybindings/ShowHideGroup.swift":
            (1, "the Show & hide card: hands the holder to its rows"),
        "KiwiDesk/Settings/Components/Keybindings/KiwiHubKeyRows.swift":
            (1, "Show & hide ▸ KiwiHub: hands the holder to its rows"),
        "KiwiDesk/Settings/Components/Keybindings/"
            + "KiwiVisionKeyRows.swift":
            (1, "Show & hide ▸ KiwiVision: hands the holder to its rows"),
        "KiwiDesk/Settings/Components/Keybindings/"
            + "KiwiShelfKeyRows.swift":
            (1, "Show & hide ▸ KiwiShelf (#761): hands the holder on"),
        "KiwiDesk/Settings/Components/KiwiVision/"
            + "KiwiVisionLensHeader.swift":
            (
                1,
                "a lens's header (#2103): hands the base layer's rows"
                    + " to the lens's one NavRow"
            ),
        "KiwiDesk/Settings/Components/Keybindings/"
            + "OrphanedShortcutsGroup.swift":
            (1, "Inactive rows: hands the holder to its rows"),
        "KiwiDesk/Settings/Components/Keybindings/"
            + "MacOSDesktopsGroup.swift":
            (1, "a section: hands the holder to its rows"),
        "KiwiDesk/Settings/Components/Keybindings/PocketGroup.swift":
            (1, "the Pocket card (#2680): hands the holder to its rows"),
        "KiwiDesk/Settings/Components/Keybindings/PocketAppRows.swift":
            (
                1,
                "the per-app Pocket keys (#2612): adds an app's one "
                    + "row, records and removes it"
            ),
        "KiwiDesk/Settings/Components/Keybindings/"
            + "TrackShortcutsOffer.swift":
            (1, "an offer: hands the holder to its rows"),
        "KiwiDesk/Settings/Sections/LayersCard.swift":
            (1, "the layer card: hands the holder to its rows"),
        "KiwiDesk/Settings/Sections/AppleShortcutsCard.swift":
            (
                1,
                "the Apple Shortcuts card (#3526): appends a row "
                    + "running a shortcut, records and removes it"
            ),
        "KiwiDesk/Settings/Sections/KeySequencesCard.swift":
            (
                1,
                "the Key sequences card (#1871): appends a leader with"
                    + " no action, hands the holder to its outline"
            ),
        "KiwiDesk/Settings/Components/Keybindings/Sequences/"
            + "SequenceEditing.swift":
            (
                1,
                "a sequence's tree, rewritten whole by its leader: an"
                    + " end key is a separate trigger (#1871)"
            ),
    ]
}
