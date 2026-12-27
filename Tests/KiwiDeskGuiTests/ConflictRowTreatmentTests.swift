import Foundation
import Testing

@testable import KiwiDesk

/// A DEAD row says so in the flow (#1126): the chord outlined in
/// `danger`, a worded caption under the row, the
/// badge in `danger`, and the record button's VoiceOver value
/// carrying the cost. Wires pinned at their use sites — the
/// shape — contiguous through the
/// gate AND the stroke, so a branch that keeps its condition and
/// stops drawing reds too. Off the main actor; one walk of the GUI tree.
@Suite("Conflict row treatment (#1126)", .tags(.census))
struct ConflictRowTreatmentTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent(
            "Sources/KiwiDesk/Settings/Components/Keybindings"
        )

    private static let needles: [String: [String]] = [
        "Recorder/KeyRecorderChrome.swift": [
            // The dead outline is drawn on the REST shape only,
            // in `danger`, gated on the flag. The geometry in
            // this needle is GLUE holding it contiguous through
            // the gate AND the stroke (tests-guards.md ▸ a drawn
            // VALUE) — not an assertion about the radius, and
            // `lineWidth` is deliberately outside it.
            "}elseifdead{RoundedRectangle(cornerRadius:5)"
                + ".strokeBorder(SettingsTheme.danger,"
        ],
        "Recorder/KeyRecorderField+Conflict.swift": [
            // The caption exists only for a dead row and speaks
            // the same sentence the badge carries.
            "guardisDead,letsentence=conflictSentence"
                + "else{returnnil}return.dead(sentence)",
            // The badge reads the same flag.
            "isDead?SettingsTheme.danger:SettingsTheme.warningInk",
        ],
        "Recorder/RecorderCaptionLines.swift": [
            // The row draws it in `danger` with its shape cue.
            // Spacing and font are glue, as above.
            "case.dead(letsentence):"
                + "deadLine(sentence).accessibilityHidden(true)",
            "privatefuncdeadLine(_text:String)->someView{"
                + "HStack(alignment:.firstTextBaseline,spacing:6){"
                + "Image(systemName:\"exclamationmark.triangle.fill\")"
                + ".accessibilityHidden(true)Text(text)"
                + ".fixedSize(horizontal:false,vertical:true)}"
                + ".font(.caption).foregroundStyle(SettingsTheme.danger)",
        ],
        "Recorder/KeyRecorderField.swift": [
            // The chrome is handed the flag…
            "RecorderButtonChrome(recording:recording,dead:isDead,",
            // …the captions go to the row's slot, drawn in the
            // field only where no row hosts it…
            "clearButtonifmarksTrailing{trailingMarks}}"
                + ".alignmentGuide(.shortcutLine){"
                + "$0[VerticalAlignment.center]}ifcaptionSlot==nil{"
                + "RecorderCaptionLines(captions:captions)}",
            // …and the tier and its sentence arrive as ONE
            // value, declared `let` with no default so the
            // memberwise init REQUIRES it: widening this to a
            // defaulted `var` is what would let a new mount
            // render the old chrome unseen.
            "letreading:ConflictReading?",
        ],
        // Every recorder mount mints that one value, and the
        // needle runs THROUGH the live set it is minted from:
        // stopping at the open paren left a mount free to pass
        // `system: .unread`, which reads every dormant chord as
        // dead (guard-prover, 2026-09-03).
        "KeybindingNavRow.swift": [
            "returnmodel.conflictReading(for:bindings[index],"
                + "in:bindings,system:system)"
        ],
        "KeybindingAppGroup+Row.swift": [
            "reading:model.conflictReading(for:binding.wrappedValue,"
                + "in:bindings,system:systemShortcutState)"
        ],
    ]

    @Test("the dead-row wires survive in their bodies")
    func wiresAreDrawn() throws {
        for (file, wants) in Self.needles {
            let url = Self.root.appendingPathComponent(file)
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\n", with: "")
            #expect(!wants.isEmpty)
            for want in wants {
                #expect(
                    source.contains(want),
                    Comment(
                        rawValue: "\(file) lost its dead-row wire: "
                            + want
                    )
                )
            }
        }
    }

    /// The Lua drawer's recorder is the third mount, in another
    /// directory.
    @Test("the Lua drawer's recorder hands the severity down")
    func luaDrawerPassesSeverity() throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Lua/"
                    + "AdvancedLuaGroup+Row.swift"
            )
        let source = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        .replacingOccurrences(of: " ", with: "")
        .replacingOccurrences(of: "\n", with: "")
        #expect(
            source.contains(
                "reading:model.conflictReading(for:binding.wrappedValue,"
                    + "in:bindings,system:systemShortcutState)"
            )
        )
    }

    /// Every recorder mount asks the model, so a row cannot keep the
    /// ⚠ of a chord an off KiwiHub side gave back to macOS (#4166),
    /// and nothing beside it reads a tier, the memo or a narrowing.
    /// By file: a second mount in one file is not seen.
    @Test("each recorder mount reads through the model alone")
    func oneReading() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let door = "SettingsModel+ConflictReading.swift"
        let owners: [String: Set<String>] = [
            "ConflictText.reading(": [door],
            "ConflictText.severity(": [],
            "LayerConflictMemo.": [
                door, "ConflictText.swift", "KeyRecorderField+Narrowing.swift",
            ],
            "SideNarrowing.of(": [door],
        ]
        var mounts: Set<String> = []
        var asking: Set<String> = []
        // `.unread` would read every dormant chord as dead.
        let live = [
            "system:systemShortcutState)", "in:bindings,system:system)",
        ]
        var found: [String: Set<String>] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let name = file.lastPathComponent
            let source = try SourceScan.strippedSource(at: file)
                .filter { !$0.isWhitespace }
            if source.contains("KeyRecorderField(") { mounts.insert(name) }
            if source.contains("model.conflictReading(for:"),
                live.contains(where: source.contains)
            {
                asking.insert(name)
            }
            for needle in owners.keys where source.contains(needle) {
                found[needle, default: []].insert(name)
            }
        }
        #expect(!mounts.isEmpty)
        #expect(asking == mounts)
        for (needle, files) in owners {
            #expect(
                found[needle, default: []] == files,
                Comment(rawValue: needle)
            )
        }
    }
}
