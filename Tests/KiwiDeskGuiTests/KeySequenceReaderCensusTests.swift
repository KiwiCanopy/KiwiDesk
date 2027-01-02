import Foundation
import Testing

/// Every read of a layer's flat rows in Core is classified by what
/// it does with a key sequence (#1871): a `.sequence` row is no
/// press row, so a reader that registers or runs rows takes
/// `KeyLayer.pressBindings`, one that asks what an action does takes
/// `actionBindings`, and the rest carry a sequence whole. A new
/// reader reds here until it is classified. The partition's own
/// spellings (`pressBindings`, `actionBindings`, `sequences`) are
/// outside the scan: taking one IS the classification.
@Suite("Key sequence reader census (#1871)", .tags(.census))
struct KeySequenceReaderCensusTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources")

    /// File → (reads, why a sequence row is right there).
    private static let readers: [String: (Int, String)] = [
        "KiwiDeskCore/App/ConfigIssues.swift":
            (1, "names the file holding a chord: a leader is a chord"),
        "KiwiDeskCore/App/KiwiCore+GuiConfigSeed.swift":
            (2, "first-run seed: an empty test, then the seed's write"),
        "KiwiDeskCore/App/KiwiCore+LiveKeybindings.swift":
            (1, "meta by chord: a leader's own meta, by its chord"),
        "KiwiDeskCore/App/KiwiCore+StructuredKeybindings.swift":
            (
                2,
                "the install's own tuples: press rows prepared, then"
                    + " the sequences built (KeySequenceInstallTests)"
            ),
        "KiwiDeskCore/Commands/KiwiCore+ShortcutCommands.swift":
            (1, "the row on a chord, a sequence by its leader"),
        "KiwiDeskCore/Commands/KiwiCore+RestoreDefaultsCommands.swift":
            (2, "the restored layer's rows: a sequence is one of them"),
        "KiwiDeskCore/Commands/KiwiCore+ShortcutBaseCommand.swift":
            (2, "the answer's rows moved, a sequence by its leader's chord"),
        "KiwiDeskCore/Commands/KiwiCore+ShortcutBaseLeft.swift":
            (5, "the answer's rows left, a sequence by its leader's chord"),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+BaseSwitch.swift":
            (1, "the base pass keeps rows by chord: a sequence whole"),
        "KiwiDeskCore/Config/DesktopBindingsFile.swift":
            (1, "a MachineConfig destination case, no layer"),
        "KiwiDeskCore/Config/MachineConfig.swift":
            (1, "a MachineConfig destination case, no layer"),
        "KiwiDeskCore/Config/MachineFile+NewerFormat.swift":
            (1, "a MachineConfig destination case, no layer"),
        "KiwiDeskCore/Config/KeyBinding+Sequence.swift":
            (1, "the partition door's own rewrite"),
        "KiwiDeskCore/Config/KeyLayer.swift":
            (1, "the initializer"),
        "KiwiDeskCore/Config/KeyLayerOverride+Codable.swift":
            (1, "an override's emptiness: a sequence is a row"),
        "KiwiDeskCore/Config/KeyLayerOverride+Copies.swift":
            (
                3,
                "a repeated row goes by sameAction, which reads a"
                    + " sequence's whole tree (KeyOverrideCopyTests)"
            ),
        "KiwiDeskCore/Config/KeyLayerOverride.swift":
            (
                7,
                "resolve and diff by combo: a profile holds or"
                    + " overrides a whole sequence (KeySequenceReaderTests"
                    + " ▸ overrideIsWhole)"
            ),
        "KiwiDeskCore/Config/NavigationChords.swift":
            (2, "the dedupe: it groups navigation rows alone"),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+LoadedPage.swift":
            (1, "rows sorted to compare: a sequence rides whole"),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+HiddenKeys.swift":
            (1, "drops navigation rows alone, taken from pressBindings"),
        "KiwiDeskCore/Config/RuleReach+KeySequences.swift":
            (
                5,
                "the key table names a sequence by its leader and"
                    + " writes its tree whole (KeyRowSequenceTests);"
                    + " a page's tree takes the stored spelling whole"
                    + " (FiledSequenceStaysCleanTests)"
            ),
        "KiwiDeskCore/Config/RuleReach+Keys.swift":
            (
                1,
                "sameShortcuts reads a tree (KeySequenceReaderTests ▸"
                    + " shapeSeesSteps)"
            ),
        "KiwiDeskCore/Config/LensLuaArg.swift":
            (2, "a lens's chord is a press row; rewrites take mappingActions"),
        "KiwiDeskCore/Config/LineupLuaArg.swift":
            (
                2,
                "a lineup rename keeps one press row; its end keys"
                    + " follow through mappingActions (#3821)"
            ),
        "KiwiDeskCore/Profiles/TrashedRows.swift":
            (3, "trashed rows kept by id, a sequence whole (#4604)"),
        "KiwiDeskCore/Config/HeldChords.swift":
            (4, "a chord is held by its row, a sequence by its leader"),
        "KiwiDeskCore/Config/ShortcutBaseSwitch.swift":
            (3, "the base switch moves a leader's chord with the rest"),
        "KiwiDeskCore/Config/SpaceShortcutRemoval.swift":
            (
                2,
                "an override's emptiness after the drop, which trims"
                    + " end keys (KeySequenceReaderTests)"
            ),
        "KiwiDeskCore/Keys/KeybindingConflicts.swift":
            (1, "a leader is judged by its chord, both ways"),
        "KiwiDeskCore/Profiles/KiwiCore+ShortcutTopUp.swift":
            (
                7,
                "top-ups judge chords free and actions by Lua: a"
                    + " leader holds its chord, an end key is a separate"
                    + " trigger (design-decisions ▸ #1871 amendment)"
            ),
        "KiwiDeskCore/Profiles/KiwiCore+SwitcherChord.swift":
            (
                3,
                "setup's ⌘⇥ answer (#3952): a leader on either chord"
                    + " holds it, so the question is not asked"
            ),
        "KiwiDeskCore/Profiles/KiwiCore+SpaceShortcutDrop.swift":
            (1, "names(_:) walks a sequence's end keys"),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+ShortcutBase.swift":
            (2, "a profile following the base switch, by chord"),
        "KiwiDeskCore/Config/KeyPageLink.swift":
            (5, "rows by id, a sequence whole (KeyRowSequenceTests)"),
        "KiwiDeskCore/Config/RenameRecord.swift":
            (4, "a rename's texts: a sequence by its end keys (#4441)"),
        "KiwiDeskCore/Config/RenameRecord+Dropped.swift":
            (
                11,
                "a row a rename took off the page, by id and action; its"
                    + " way back asks the chords, a leader's too"
                    + " (RenameRecordDroppedTests)"
            ),
        "KiwiDeskCore/Config/RenameRecord+Incoming.swift":
            (
                5,
                "an outside write's texts: a sequence by its end keys"
                    + " (#4477); a layer added again, for the dedupe:"
                    + " a leader has no action (#4575)"
            ),
        "KiwiDeskCore/Config/RenameRecord+TakenBack.swift":
            (3, "a Space rename's texts: a sequence by its end keys (#4435)"),
        "KiwiDeskCore/Profiles/RenamedEntries.swift":
            (
                4,
                "a new profile's rows by sameAction, a sequence whole"
                    + " (RenamedEntriesTests)"
            ),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+Renames.swift":
            (3, "a renamed Space's rows; no sequence turns navigation"),
        "KiwiDeskCore/Config/KeyRowTable+Chords.swift":
            (4, "a leader's chord is respelled, its tree stays whole"),
        "KiwiDeskCore/Config/KeyRowTable+Files.swift":
            (2, "every row in and out of the table, a sequence whole"),
        "KiwiDeskCore/Profiles/RuleReachSnapshot+KeyEncode.swift":
            (2, "a layer kept whole, and whether a chord is held"),
    ]

    /// A `.bindings` read, not the manager's `bindings(for:)`.
    private static let pattern = try! NSRegularExpression(
        pattern: #"\.bindings\b(?!\s*\()"#
    )

    @Test("every Core reader of a layer's rows is classified")
    func readersAreClassified() throws {
        let files = try SourceScan.censusSources(
            under: Self.root.appendingPathComponent("KiwiDeskCore")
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
                found[String(file.path.dropFirst(Self.root.path.count + 1))] =
                    hits
            }
        }
        #expect(!found.isEmpty)
        #expect(
            found == Self.readers.mapValues(\.0),
            "unclassified or moved: \(found.sorted { $0.key < $1.key })"
        )
    }

    @Test("the hotkey install reads press rows alone")
    func installTakesPressRows() throws {
        let text = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "KiwiDeskCore/App/KiwiCore+StructuredKeybindings.swift"
            )
        )
        // The whole loop header, so a needle kept beside a widened
        // walk reds too.
        #expect(
            text.contains(
                "for (index, binding) in layer.pressBindings.enumerated()\n"
            )
        )
        #expect(text.contains("prepareSequences(layer, lua: lua)"))
    }
}
