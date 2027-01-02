import Foundation
import Testing

/// Every read of a layer's flat rows in the GUI tree is classified
/// by what it does with a key sequence (#1871), as
/// `KeySequenceReaderCensusTests` does for Core: a reader that
/// registers or runs rows takes `KeyLayer.pressBindings`, one that
/// asks what an action does takes `actionBindings`, one rewriting an
/// action takes `mappingActions`, and the rest carry a sequence
/// whole. A new reader reds here until it is classified; the
/// partition's own spellings are outside the scan. Trade: the
/// needle sees a `.bindings` read only, so a reader handed a
/// layer's rows as a `[KeyBinding]` value or binding (the Key
/// sequences card's subtree, `NavRow`'s caption) is review's.
@Suite("Key sequence GUI reader census (#1871)", .tags(.census))
struct KeySequenceGuiReaderCensusTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources")

    /// File under `Sources/KiwiDesk` → (reads, why a sequence row
    /// is right there).
    private static let readers: [String: (Int, String)] = [
        "Jump/JumpPanelController+Shortcuts.swift":
            (1, "names a gesture's action by catalogue (#1873)"),
        "Onboarding/OnboardingKeys+Chords.swift":
            (2, "chord by Lua: a leader's empty Lua never matches"),
        "Onboarding/OnboardingKeys+Toggles.swift":
            (1, "chord by Lua: an end key is no chord to teach"),
        "Settings/SettingsModel+TrashedRows.swift":
            (
                7,
                "a switch added again, by its Lua or an end key's; a"
                    + " sequence takes its opened ids whole (#4604)"
            ),
        "Settings/SettingsModel+HeldChords.swift":
            (6, "a delete's and saved rows by id and chord; a sequence whole"),
        "Settings/BindingRevertSet+Switches.swift":
            (4, "rows back by id; a sequence gets its end keys back"),
        "Settings/BindingRevertSet.swift":
            (2, "↺ walks press rows; a sequence reverts whole"),
        "Settings/Components/Keybindings/KeybindingCatalog+DisplayName.swift":
            (
                2,
                "the naming roster's Desktops; a sequence is named by its "
                    + "label"
            ),
        "Settings/Components/Keybindings/SystemShortcutState.swift":
            (
                2,
                "a leader holds its chord as a row does (#3319); the "
                    + "layer judges its press path (#3504)"
            ),
        "Settings/Components/Keybindings/Sequences/"
            + "SequenceNodeRow+Recorder.swift":
            (1, "the card's own rows: a leader judged by its chord"),
        "Settings/Components/Keybindings/ShortcutsFamilyRows+Draft.swift":
            (2, "Desktops, lenses, bound moves; a leader runs none of them"),
        "Settings/Components/Keybindings/ShortcutReachSlot.swift":
            (1, "each row's reach, a leader's among them, for one width"),
        "Settings/Components/Keybindings/ShortcutsGates.swift":
            (1, "the Lua drawer lists .custom rows; a sequence is none"),
        "Settings/Components/KiwiVision/KiwiVisionLensHeader.swift":
            (3, "lens chord by Lua; the default layer's rows ride whole"),
        "Settings/Components/Simple/SimpleCoverage.swift":
            (1, "an Open application row by kind: a sequence is none"),
        "Settings/Components/Simple/SimpleKiwiHubKeys.swift":
            (1, "KiwiHub's chord by Lua: a leader never matches"),
        "Settings/Components/Simple/SimpleShortcutCards.swift":
            (2, "the apps card's rows: a sequence rides whole"),
        "Settings/KeyLayer+KeepIDs.swift":
            (
                5,
                "ids across a reload: an equal leader keeps its steps'"
                    + " too, a changed one its own id"
            ),
        "Settings/Sections/ShortcutsSection.swift":
            (2, "the page's editable rows: a sequence rides whole"),
        "Settings/SettingsModel+AppWide.swift":
            (1, "sided chords: a leader keeps a side as a row does"),
        "Settings/SettingsModel+KeyReach.swift":
            (2, "the row a checklist asks about, by its id"),
        "Settings/SettingsModel+LayerReach.swift":
            (
                2,
                "sameRows compares a sequence's whole tree; a layer's"
                    + " row ids"
            ),
        "Settings/SettingsModel+LayerReachEdit.swift":
            (2, "a delete counts the layer's own rows whole"),
        "Settings/SettingsModel+LuaWell.swift":
            (1, "Cancel on a new Lua binding takes its own row"),
        "Settings/SettingsModel+OpenRow.swift":
            (3, "the open row by its id, or a key inside a sequence"),
        "Settings/SettingsModel+LiveShortcuts.swift":
            (
                7,
                "a written chord takes a leader's chord as a row's; a"
                    + " written sequence is found whole, by its leader;"
                    + " the opened chords by id, for the rows a rename"
                    + " took off the page (#4477)"
            ),
        "Settings/SettingsModel+LiveWrite.swift":
            (2, "a top-up's rows, added beside whatever is there"),
        "Settings/DesktopCapability.swift":
            (1, "bound Desktop moves by exact Lua; a leader is none"),
        "Settings/SettingsModel+Reset.swift":
            (5, "reset keeps a sequence unless the seed takes its leader"),
        "Settings/SettingsModel+RevealLanding.swift":
            (1, "a reveal finds a sequence by id: its card"),
        "Settings/SettingsModel+Root.swift":
            (
                2,
                "Simple's hidden Lua and Apple Shortcut rows: a "
                    + "sequence is neither"
            ),
        "Settings/SettingsModel+ShortcutBase.swift":
            (5, "a leader left on ⌃⌥ is listed by its chord"),
        "Settings/SettingsRevertRegister+Rules.swift":
            (3, "the base revert takes a leader's saved spelling alone"),
        "Settings/SettingsModel+ShortcutRevert.swift":
            (1, "a layer back whole: its rows' picks go, by id"),
        "Settings/SettingsValueReadout+ShortcutsGlyphs.swift":
            (1, "the naming roster's Desktops: a leader names none"),
        "Settings/SettingsModel+SwitcherRestore.swift":
            (1, "who holds ⌘⇥: a leader on it is another action"),
        "Settings/SettingsModel+TenthSpaceRestore.swift":
            (1, "a Space's row on ⌃⌥0 by its Lua: a leader names none"),
        "Shortcuts/KeySequenceHintController.swift":
            (1, "the running sequence appended whole for its hint"),
        "Shortcuts/ShortcutsOpenBinding.swift":
            (1, "an opener's chord by Lua: a leader never matches"),
        "Shortcuts/ShortcutsReference+Bands.swift":
            (3, "build() strips sequences first: press rows alone"),
        "Shortcuts/ShortcutsReference+PocketApps.swift":
            (1, "build() strips sequences first: press rows alone"),
        "Shortcuts/ShortcutsReference.swift":
            (4, "strips openers; sequences list by path (#1871)"),
        "Settings/KeyRowEdits.swift":
            (1, "row ids alone: which picks still have a row"),
    ]

    /// A `.bindings` read, not a `bindings(for:)` call.
    private static let pattern = try! NSRegularExpression(
        pattern: #"\.bindings\b(?!\s*\()"#
    )

    @Test("every GUI reader of a layer's rows is classified")
    func readersAreClassified() throws {
        let files = try SourceScan.censusSources(
            under: Self.root.appendingPathComponent("KiwiDesk")
        )
        #expect(!files.isEmpty)
        var found: [String: Int] = [:]
        for file in files {
            let text = try SourceScan.strippedSource(at: file)
            let hits = Self.pattern.numberOfMatches(
                in: text,
                range: NSRange(text.startIndex..., in: text)
            )
            if hits > 0 {
                let base = Self.root.appendingPathComponent("KiwiDesk").path
                found[String(file.path.dropFirst(base.count + 1))] = hits
            }
        }
        #expect(!found.isEmpty)
        #expect(
            found == Self.readers.mapValues(\.0),
            "unclassified or moved: \(found.sorted { $0.key < $1.key })"
        )
    }
}
