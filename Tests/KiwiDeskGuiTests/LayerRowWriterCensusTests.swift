import Foundation
import Testing

/// Every write to a layer's rows, in both trees, is classified: it
/// takes `NavigationChords`, is driven by
/// `NavigationChordWriterTests`, or says why it cannot give a
/// navigation action a second chord (#1807, profiles-keymap.md ▸ A
/// navigation action holds one chord per layer). A new writer reds
/// here until it is classified.
///
/// Scope: an assignment to `.bindings` (whole, by index or to one
/// field of an indexed row), a
/// mutating call on it — and, since a row
/// view writes through a holder named anything, every file declaring
/// a writable `[KeyBinding]` holder (`@Binding`, `Binding<…>`,
/// `inout`). A write through `.layers =` or a `KeyLayer(` built with
/// rows is outside both scans (profiles-keymap.md).
@Suite("Layer row writer census (#1807)", .tags(.census))
struct LayerRowWriterCensusTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources")

    /// File → (writes, why it holds the rule).
    private static let writers: [String: (Int, String)] = [
        "KiwiDesk/Settings/SettingsModel+LuaWell.swift":
            (1, "Cancel on a new Lua binding removes it (#4152)"),
        "KiwiDesk/Settings/SettingsModel+OpenRow.swift":
            (1, "one open row, by id: a Lua well's fields (#4152)"),
        "KiwiDeskCore/Config/NavigationChords.swift": (1, "the dedupe itself"),
        "KiwiDeskCore/Config/KeyRowTable+Chords.swift":
            (1, "respells a row's chord in place, adds none (#4396)"),
        "KiwiDeskCore/Config/KeyBinding+Sequence.swift":
            (
                1,
                "mappingActions (#1871): rewrites or drops rows and end"
                    + " keys in place, adds none — the Space drop"
                    + " (#1827) and the Space rename, which then takes"
                    + " the dedupe (driven)"
            ),
        "KiwiDeskCore/Profiles/KiwiCore+ShortcutTopUp.swift":
            (
                1,
                "the digit, Desktop and generation top-ups' one"
                    + " append: adds only actions no profile binds"
                    + " (DigitTopUpOverrideTests,"
                    + " DesktopShortcutTopUpTests,"
                    + " DefaultShortcutGenerationTests)"
            ),
        "KiwiDeskCore/Profiles/KiwiCore+SwitcherChord.swift":
            (
                1,
                "setup's ⌘⇥ answer (#3952): the last-app row's chord in"
                    + " place, adds no row, and only where no other row"
                    + " has either chord (SwitcherChordTests)"
            ),
        "KiwiDesk/Settings/SettingsModel+LiveWrite.swift":
            (
                1,
                "draft adopts a top-up's rows: refuses an action the"
                    + " layer already runs (DesktopShortcutDraftTests)"
            ),
        "KiwiDesk/Settings/SettingsModel+LiveShortcuts.swift":
            (
                2,
                "an outside write's rows, by sameAction, a gained chord"
                    + " leaving any other row; a sequence's id"
                    + " (RuleKeepDraftTests, DraftRowIDTests)"
            ),
        "KiwiDesk/Settings/SettingsModel+Reset.swift":
            (
                1,
                "reset: drops every user row on a shipped verb"
                    + " (driven)"
            ),
        "KiwiDeskCore/Commands/KiwiCore+ShortcutBaseLeft.swift":
            (
                2,
                "set_shortcut_base's answer (#4363): a copy of the shared"
                    + " rows, less the page's, never stored"
            ),
        "KiwiDeskCore/Commands/KiwiCore+RestoreDefaultsCommands.swift":
            (
                1,
                "shortcut.restore_defaults (#4363): the default layer's"
                    + " rows from ShortcutRestore.rows, as Settings'"
                    + " Restore Defaults (RestoreDefaultsCommandsTests)"
            ),
        "KiwiDeskCore/App/KiwiCore+GuiConfigSeed.swift":
            (1, "first-run seed: one row per action by construction"),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+HiddenKeys.swift":
            (1, "takes the dedupe, and only removes rows (#4302)"),
        "KiwiDeskCore/Config/RuleReach+KeySequences.swift":
            (
                2,
                "an outside write's tree lands whole on its leader,"
                    + " adding no action row (#3124,"
                    + " KeyRowSequenceTests); a page's tree swaps for"
                    + " the stored one that runs the same, row for row"
                    + " (#4294)"
            ),
        "KiwiDesk/Settings/KeyLayer+KeepIDs.swift":
            (
                2,
                "a reload's row, or a changed one's id (KeepBindingIDsTests)"
            ),
        "KiwiDesk/Settings/Sections/ShortcutsSection.swift":
            (1, "layer editor: writes back the rows it was handed"),
        "KiwiDesk/Settings/Components/Simple/SimpleShortcutCards.swift":
            (
                1,
                "Simple's default-layer rows (#2737): written back"
                    + " whole, as the layer editor's"
            ),
        "KiwiDesk/Settings/SettingsRevertRegister+Rules.swift":
            (
                1,
                "base revert (#2412): each row the switch moved swapped"
                    + " one for one for its saved row, adds none"
            ),
        "KiwiDesk/Settings/BindingRevertSet.swift":
            (
                1,
                "revert (#2412): an action's rows become exactly the"
                    + " saved ones, every action whose chord moved"
                    + " taken with it (BindingRevertSetTests)"
            ),
        "KiwiDesk/Settings/BindingRevertSet+Switches.swift":
            (
                1,
                "a layer's or lens's way back: its rows return where no"
                    + " other has their chord or action (#4582,"
                    + " LayerRevertRenameTests)"
            ),
        "KiwiDeskCore/Config/LineupLuaArg.swift":
            (
                1,
                "lineup rename: drops a stale row of the new name; the"
                    + " rewrite goes through mappingActions (#3821,"
                    + " LineupRenameTests)"
            ),
        "KiwiDeskCore/Config/LensLuaArg.swift":
            (
                1,
                "lens rename: drops a stale row of the new name; the"
                    + " rewrite goes through mappingActions (#2103,"
                    + " #1871, ShortcutsLensRowsTests)"
            ),
        "KiwiDesk/Shortcuts/KeySequenceHintController.swift":
            (
                1,
                "hint panel (#1871): appends the running sequence to a"
                    + " copy it draws, never a stored row"
            ),
        "KiwiDesk/Shortcuts/ShortcutsReference.swift":
            (
                2,
                "shortcuts panel: removes rows from a copy it draws,"
                    + " its openers and the key sequences (#1871)"
            ),
        "KiwiDeskCore/Config/ShortcutBaseSwitch.swift":
            (
                1,
                "the Shortcuts use switch: rewrites a row's chord in"
                    + " place, adds no row, then takes the dedupe"
                    + " (#2460, ShortcutBaseSwitchTests)"
            ),
        "KiwiDeskCore/Config/KeyLayer.swift": (1, "the initializer"),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+ShortcutBase.swift":
            (
                1,
                "a profile following the Shortcuts use switch: keeps a"
                    + " shared row its own row would replace at the new"
                    + " chord on the old one, the one chord that row"
                    + " has there (#2460, KeyLayerOverrideFollowTests)"
            ),
        "KiwiDeskCore/Config/HeldChords.swift":
            (
                2,
                "rows that run nothing hold chords through the base switch"
                    + " and leave again: adds none (#4579,"
                    + " LayerRevertRenameTests)"
            ),
        "KiwiDesk/Settings/SettingsModel+ShortcutBase.swift":
            (
                1,
                "the rows left on ⌃⌥: a copy with the held rows, never"
                    + " stored (#4579)"
            ),
        "KiwiDeskCore/Profiles/TrashedRows.swift":
            (
                1,
                "a layer's delete leaves the trashed rows to the encode:"
                    + " only rows the files had, each in its old place"
                    + " (#4604, LayerRevertRenameTests)"
            ),
        "KiwiDesk/Settings/SettingsModel+TrashedRows.swift":
            (
                1,
                "a switch added again takes its opened row's id, in"
                    + " place: adds none (#4604, LayerRevertRenameTests)"
            ),
        "KiwiDesk/Settings/SettingsModel+HeldChords.swift":
            (
                1,
                "a copy of the saved page with the rows its profile leaves"
                    + " out, never stored (#4579)"
            ),
        "KiwiDesk/Settings/Components/KiwiVision/"
            + "KiwiVisionLensHeader.swift":
            (
                1,
                "a lens's header (#2103): the NavRow's binding setter,"
                    + " writing back the rows the row itself edited"
            ),
        "KiwiDeskCore/Config/KeyPageLink.swift":
            (
                3,
                "the shortcut.* verbs on the page: a row added, removed"
                    + " or replaced by its id; shortcut.set refuses an"
                    + " action already bound"
                    + " (ShortcutSecondKeyCommandsTests)"
            ),
        "KiwiDeskCore/Config/RenameRecord.swift":
            (
                2,
                "a rename taken back: each row in place, and one it"
                    + " dropped only where no navigation row has the"
                    + " action (#4441, RenameRecordDroppedTests)"
            ),
        "KiwiDeskCore/Config/RenameRecord+Dropped.swift":
            (
                1,
                "a row the rename took off the page, back only where no"
                    + " row has the action (#4477, SpaceRenameReachTests)"
            ),
        "KiwiDeskCore/Config/RenameRecord+Incoming.swift":
            (
                2,
                "an outside write's rows in place, their Space's name"
                    + " changed: adds none (#4477, SpaceRenameReachTests);"
                    + " a layer added again loses the keys the renames"
                    + " take off the page, then the dedupe (#4582,"
                    + " LayerRevertRenameTests)"
            ),
        "KiwiDeskCore/Config/RenameRecord+TakenBack.swift":
            (
                2,
                "the Space renames alone taken back: as RenameRecord's,"
                    + " each row in place and the dropped ones it"
                    + " returns (#4435, SpaceRenameDiffRowTests)"
            ),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+Renames.swift":
            (
                1,
                "a renamed Space's Lua row becomes a navigation row only"
                    + " where the layer has none for the action (#4441)"
            ),
        "KiwiDeskCore/Config/KeyRowTable+Files.swift":
            (
                1,
                "the shared rows laid back into their layers"
                    + " (KeyRowEditTests)"
            ),
    ]

    private static let holderPattern = try! NSRegularExpression(
        pattern:
            #"Binding<\[KeyBinding\]>"#
            + #"|@Binding\s+var\s+\w+\s*:\s*\[KeyBinding\]"#
            + #"|inout\s+\[KeyBinding\]"#
    )

    private static let pattern = try! NSRegularExpression(
        pattern: #"\.bindings(\[[^\]]*\](\.\w+)?)?\s*(=(?!=)|\+=)"#
            + #"|\.bindings\.(append|insert|remove\w*|replaceSubrange)\b"#
    )

    /// File → matches of `regex` over both trees, comments stripped.
    private func scan(
        _ regex: NSRegularExpression
    ) throws -> [String: Int] {
        var found: [String: Int] = [:]
        for tree in ["KiwiDeskCore", "KiwiDesk"] {
            let files = try SourceScan.censusSources(
                under: Self.root.appendingPathComponent(tree)
            )
            #expect(!files.isEmpty)
            for file in files {
                let text = try SourceScan.strippedSource(at: file)
                let hits = regex.numberOfMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text)
                )
                if hits > 0 {
                    let key = String(
                        file.path.dropFirst(Self.root.path.count + 1)
                    )
                    found[key] = hits
                }
            }
        }
        #expect(!found.isEmpty)
        return found
    }

    @Test("every writable row holder is classified")
    func holdersAreClassified() throws {
        let found = try scan(Self.holderPattern)
        #expect(
            found == Self.holders.mapValues(\.0),
            "unclassified or moved: \(found.sorted { $0.key < $1.key })"
        )
    }

    @Test("every layer row writer is classified")
    func writersAreClassified() throws {
        var found: [String: Int] = [:]
        for tree in ["KiwiDeskCore", "KiwiDesk"] {
            let files = try SourceScan.censusSources(
                under: Self.root.appendingPathComponent(tree)
            )
            #expect(!files.isEmpty)
            for file in files {
                let text = try SourceScan.strippedSource(at: file)
                let hits = Self.pattern.numberOfMatches(
                    in: text,
                    range: NSRange(text.startIndex..., in: text)
                )
                if hits > 0 {
                    found[
                        String(file.path.dropFirst(Self.root.path.count + 1))
                    ] = hits
                }
            }
        }
        #expect(!found.isEmpty)
        #expect(
            found == Self.writers.mapValues(\.0),
            "unclassified or moved: \(found.sorted { $0.key < $1.key })"
        )
    }
}
