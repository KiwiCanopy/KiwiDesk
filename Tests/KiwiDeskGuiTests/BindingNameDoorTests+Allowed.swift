/// The classified `.label` reads `BindingNameDoorTests` compares
/// the trees against.
extension BindingNameDoorTests {
    /// Every `.label` READ in a binding-handling file outside the
    /// home, by file, exact count and reason. Keyed on the subject
    /// rather than on how it is compared: any new read reds until
    /// it is routed through the door or classified here.
    static let allowed: [String: (count: Int, reason: String)] = [
        // A key sequence's names (#1871): a leader or a key that
        // opens more keys runs no catalog action, so its stored
        // name is its only name.
        "KeySequence.swift": (
            1,
            "the leader's stored name, the hint panel's title"
        ),
        "KiwiCore+SequenceLuaAPI.swift": (
            2,
            "define_sequence: a step's name, read from its Lua table"
                + " into the step's stored binding"
        ),
        "KiwiCore+ShortcutGroups.swift": (
            1,
            "shortcut.list: a sequence entry carries its stored name"
        ),
        "KeySequenceHint.swift": (
            2,
            "a key sequence node's own name (#1871): a leader or a"
                + " key that opens more keys runs no catalog action;"
                + " and SidedChordWords.label, an unnamed crumb's"
                + " spoken chord (#3381)"
        ),
        "ShortcutsFilterEntry.swift": (
            2,
            "SettingsCensusLabel.label: a setting row's own title; and"
                + " a sequence's stored name, which the filter matches"
                + " as its row draws it (#4152)"
        ),
        "SequencePathWords.swift": (
            1,
            "SidedChordWords.label, a chord's spoken words — no "
                + "binding's label is read"
        ),
        "SequenceNodeRow+Recorder.swift": (
            1,
            "SidedChordWords.label, a chord's spoken words — no "
                + "binding's label is read"
        ),
        "SequenceNodeRow.swift": (
            1,
            "a sequence's or a branch's own name, typed in its field"
                + " (#4152)"
        ),
        "KeyRowTable+Edits.swift": (
            3,
            "compares a page row's stored label with the shared row's,"
                + " to keep the shared words; none is shown (#4302)"
        ),
        "SequenceTree.swift": (
            1,
            "a catalogue pick stores its command's English label, as"
                + " a navigation row does (#1871)"
        ),
        "ShortcutsGates.swift": (
            1,
            "a census row's text label key, matched to a reveal "
                + "anchor — no binding's label is read (#3260)"
        ),
        "ShortcutsPagePart.swift": (
            1,
            "a census row's text label key, matched to a reveal "
                + "anchor — no binding's label is read (#3060)"
        ),
        "KeyRecorderField+Narrowing.swift": (
            1,
            "SidedChordWords.label, a chord's spoken words — no "
                + "binding's label is read (#3256)"
        ),
        "SimpleKiwiHubKeys.swift": (
            1,
            "SidedChordWords.label, a chord's spoken words — no "
                + "binding's label is read (#2737)"
        ),
        "ShortcutsOpenBinding.swift": (
            3,
            "SidedChordWords.label, the spoken chord of a Pocket key, "
                + "an app's Pocket key and a KiwiHub side — no "
                + "binding's label is read (#2612, #2941, #4166)"
        ),
        "KeybindingAppGroup+Row.swift": (
            2,
            "an application row's label IS the added app's name: "
                + "its recorder's spoken name, and the row's name "
                + "where the Lua names no bundle (#2708)"
        ),
        "KeybindingAppGroup.swift": (
            2,
            "application rows sort by their app-name label"
        ),
        "ShortcutsReference+Bands.swift": (
            3,
            "an application row's app-name label when no bundle id "
                + "names it, and the rows' sort by that name; a key "
                + "sequence's leader and branch names, its path's own "
                + "names (#1871)"
        ),
        "ShortcutsReference+PocketApps.swift": (
            2,
            "the Apps band's sort by each launch row's app name, "
                + "read off both sides of the comparison"
        ),
        "KeybindingCatalog+PocketApps.swift": (
            1,
            "a NavCommand's label written into the Pocket key row it "
                + "creates (#2612)"
        ),
        "KeybindingImportClassifier.swift": (
            5,
            "a NavCommand's or shape's label WRITTEN into a binding: "
                + "the stored identifier, never displayed"
        ),
        "KeybindingCatalog+Layers.swift": (
            1,
            "a NavCommand's label written into a binding on rename"
        ),
        "KeybindingCatalog+Lineups.swift": (
            2,
            "a lineup row's stored label, which Core writes (#3821), "
                + "and a Space row's, SpaceLuaArg.label (#4472)"
        ),
        "LineupLuaArg.swift": (
            1,
            "a lineup rename compares a binding's label with the one "
                + "the catalog wrote, and writes the new name's (#3821)"
        ),
        "SpaceLuaArg.swift": (
            1,
            "a Space rename compares a binding's label with the one "
                + "the catalog wrote, and writes the new name's (#4459)"
        ),
        "DefaultKeybindings.swift": (
            3,
            "SpaceLuaArg.label: a seeded Space row's stored label (#4459)"
        ),
        "KeybindingCatalog.swift": (
            3,
            "SpaceLuaArg.label: a Space row's stored label (#4459)"
        ),
        "KeybindingCatalog+Lenses.swift": (
            1, "LensLuaArg.label: a lens row's stored label (#4362)"
        ),
        "LensLuaArg.swift": (
            1, "a lens rename compares it with the catalog's (#2103)"
        ),
        "KeybindingNavRow.swift": (
            1,
            "a NavCommand's label stored on the binding it creates"
        ),
        "ShortcutsReference+Gestures.swift": (
            2,
            "a gesture row's own label beside its badge, named by "
                + "GestureListWords, never a binding's (#1873), and "
                + "read again as the key that merges one command's "
                + "rows into one (#3570)"
        ),
        "OnboardingGestures.swift": (
            1,
            "SidedChordWords.label speaks a gesture's chord; no "
                + "binding label is read (#1873)"
        ),
        "JumpPanelController+Shortcuts.swift": (
            1,
            "a built ShortcutRow's display label"
        ),
        // Core (#2116): it stores and compares the label and never
        // names a binding for display.
        "KeyLayer.swift": (
            6,
            "the type's own coding keys, equality and sameAction"
        ),
    ]
}
