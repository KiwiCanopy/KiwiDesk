import Foundation
import Testing

@testable import KiwiDesk

/// The App Rules rows are wired to what #1608 split them for.
///
/// Nothing headless can click a `Menu`, so what a row CAN write
/// is held on its source. Every clause is scoped to a file or a
/// brace-balanced body, never the whole tree, because a
/// file-wide needle is satisfied by a neighbour
/// (`AppRulesAddOnSelectTests`, 2026-09-22).
@Suite("App Rules list wiring (#1608)", .tags(.census))
struct AppRuleListsWiringTests {
    private static func squashed(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined()
    }

    private func raw(_ file: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Sections/" + file
            )
        let text = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        // A read that came back empty fails-open every negative
        // clause below.
        #expect(text.count > 400, "\(file) read empty")
        return text
    }

    private func source(_ file: String) throws -> String {
        Self.squashed(try raw(file))
    }

    /// The brace-balanced body after `signature` in `file`.
    private func body(
        of signature: String,
        in file: String
    ) throws -> String {
        let text = try raw(file)
        let offset = try #require(
            text.range(of: signature),
            "\(signature) is gone from \(file)"
        )
        var cursor = text.distance(
            from: text.startIndex,
            to: offset.upperBound
        )
        let found = try #require(
            SourceScan.balanced(
                Array(text),
                from: &cursor,
                open: "{",
                close: "}"
            ),
            "\(signature) has no balanced body to read"
        )
        return Self.squashed(found)
    }

    /// The scope fix itself: the chip editor hangs under the FLOAT
    /// row, and the Space row mounts none — its one pattern is
    /// composed in a popover off its scope cell (#1608 ▸ amended by
    /// #3341, #3373).
    @Test("the pattern editor lives in the Float row alone")
    func patternEditorScopesToFloat() throws {
        #expect(
            try source("AppRuleFloatRow.swift")
                .contains("WindowTitleEditor("),
            "the Float row no longer mounts the pattern editor"
        )
        // Every file the Space row spans, so an extension beside it
        // cannot mount the editor unseen.
        let spaceRow = try SourceScan.censusSources(
            under: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings")
        )
        .filter { $0.lastPathComponent.hasPrefix("AppRuleSpaceRow") }
        .map { try source($0.lastPathComponent) }
        .joined()
        #expect(
            !spaceRow.isEmpty && !spaceRow.contains("WindowTitleEditor"),
            Comment(
                rawValue:
                    "the Space row mounts the chip editor — a "
                    + "pattern list under it reads as scoping the "
                    + "whole row (#1608, #3341)"
            )
        )
    }

    /// A rule must say something, by construction: the Space
    /// menu offers only Spaces, and the one way out of a list is
    /// its trash — which the section, not the row, performs. So
    /// the row's own writes to the stores are the pick of a Space,
    /// one per store (#3341); counted, so a `= .none` or a
    /// `removeValue` reds as surely as a `= nil`. A move between
    /// the stores takes `SpaceRuleEdit`, whose every drop is paired
    /// with a write of the same Space (`SpaceRuleEditTests`).
    @Test("the Space row never writes an absent Space")
    func spaceRowWritesNoAbsence() throws {
        // Comparisons blanked first: `appRules[app] == base` is a
        // read. Every subscript assignment counts, however its
        // index is spelled, and the one allowed is the pick whole,
        // up to its closing brace.
        let row = try source("AppRuleSpaceRow.swift")
            .replacingOccurrences(of: "==", with: "≡")
            .replacingOccurrences(of: "!=", with: "≠")
        let store = try NSRegularExpression(
            pattern: #"[aA]ppRules\[[^\]]*\]="#
        )
        let writes = store.numberOfMatches(
            in: row,
            range: NSRange(row.startIndex..., in: row)
        )
        #expect(
            writes == 2
                && row.contains("model.config.appRules[row.app]=space}")
                && row.contains(
                    "model.config.titledAppRules[row.key]=space}"
                )
                && !row.contains("removeValue")
                && !row.contains("$model")
                && !row.contains("config.appRules="),
            Comment(
                rawValue:
                    "the Space row writes its store other than by "
                    + "picking a Space — a row left saying nothing "
                    + "is the state #1022 and #1608 forbid"
            )
        )
        // The scope cell moves a rule only through `SpaceRuleEdit`.
        let scope = try source("AppRuleSpaceRow+Scope.swift")
            .replacingOccurrences(of: "==", with: "≡")
            .replacingOccurrences(of: "!=", with: "≠")
        let scopeWrites = store.numberOfMatches(
            in: scope,
            range: NSRange(scope.startIndex..., in: scope)
        )
        #expect(
            scopeWrites == 0 && !scope.contains("removeValue")
                && scope.contains("SpaceRuleEdit.setFragment("),
            "the scope cell writes a Space store beside SpaceRuleEdit"
        )
    }

    /// The deletion focus lands on a control that can HOLD it
    /// (#816): the Space menu, or the trash while the menu is
    /// greyed for want of a Space.
    @Test("the Space row's focus falls back to the trash")
    func spaceFocusFallsBack() throws {
        let file = "AppRuleSpaceRow.swift"
        #expect(
            try body(
                of: "private func focusValue(menu: Bool) -> String",
                in: file
            ).contains(
                Self.squashed(
                    "menu == gates.hasSpaces ? row.key : row.key + "
                        + "\"\\u{0}\""
                )
            ),
            "the focus no longer follows the Space menu's grey"
        )
        // Contiguous with each control's own chain, so a binding
        // moved onto another control reds. The controls a row draws
        // past its scope cell (#3341).
        let row = try body(of: "private var controls: some View", in: file)
        #expect(
            row.contains(
                Self.squashed(
                    "spaceMenu .focused($returningRow, "
                        + "equals: focusValue(menu: true))"
                )
            )
                && row.contains(
                    Self.squashed(
                        "onDelete: onDelete) "
                            + ".focused($returningRow, "
                            + "equals: focusValue(menu: false))"
                    )
                ),
            "the menu or the trash no longer carries its focus value"
        )
    }

    /// A row composing its first pattern holds no stored rule, and
    /// its trash is the way back out — so it stays enabled.
    @Test("a composing Float row keeps its trash")
    func composingRowKeepsItsTrash() throws {
        #expect(
            try source("AppRuleFloatRow.swift").contains(
                Self.squashed(
                    "onDelete: onDelete ) "
                        + ".disabled(scope == .never && !editingTitles)"
                )
            ),
            Comment(
                rawValue:
                    "the Float trash no longer stays live while "
                    + "a first pattern is composed — the user "
                    + "cannot back out of the editor (#1608)"
            )
        )
    }

    /// The titled choice must NOT clear the float rule: a bare
    /// rule may be the row's only stored rule, and clearing it
    /// dropped the row mid-composition (#1022).
    /// The title editor's writes reach the Float rules through the
    /// one `FloatFacet.settingPatterns`, and the first pattern and
    /// the last one's removal hold the editor open (#1022, #2103
    /// ruling 43): the editor edits a list and knows no rule.
    private func titleEditorWritesTheRules() throws {
        let binding = try body(
            of: "private var titlePatterns: Binding<[String]>",
            in: "AppRuleFloatRow.swift"
        )
        #expect(binding.contains("FloatFacet.settingPatterns("))
        #expect(
            binding.contains(
                Self.squashed(
                    "if wasEmpty || patterns.isEmpty { "
                        + "titlesEditing.wrappedValue = true }"
                )
            )
        )
        #expect(
            try source("AppRuleFloatRow.swift")
                .contains("patterns:titlePatterns,")
        )
        // Exactly once: a second write after the conditional would
        // keep the needle and hold the editor open on every edit.
        #expect(
            binding.occurrences(of: "titlesEditing.wrappedValue=true") == 1
        )
    }

    @Test("opening the pattern editor clears no float rule")
    func openTitlesKeepsTheRule() throws {
        try titleEditorWritesTheRules()
        let open = try body(
            of: "private func openTitles()",
            in: "AppRuleFloatRow.swift"
        )
        #expect(
            !open.contains("floatRules"),
            Comment(
                rawValue:
                    "openTitles writes the float rules again — a "
                    + "float-only row vanishes from the list "
                    + "mid-composition (#1022)"
            )
        )
        #expect(
            try source("AppRuleFloatRow.swift").contains(
                Self.squashed("Button(titledLabel) { openTitles() }")
            )
        )
    }

    /// A label inside a native `Menu` draws no chevron of its own:
    /// AppKit adds its indicator and moves a label's image to the
    /// front, so the value read with a chevron at each end.
    @Test(
        "the value menus leave the chevron to AppKit",
        arguments: ["AppRuleSpaceRow.swift", "AppRuleFloatRow.swift"]
    )
    func menusDrawNoChevron(file: String) throws {
        let source = try source(file)
        let labels = source.occurrences(of: "AppRuleMenuLabel(")
        #expect(labels == 1)
        #expect(source.occurrences(of: ",chevron:false)") == labels)
    }

    /// The grey rides the Space MENU: moved onto any other control
    /// the menu stays live with nothing to pick (#1022).
    @Test("the Space menu itself greys without a Space")
    func spaceMenuGreys() throws {
        #expect(
            try body(
                of: "private var spaceMenu: some View",
                in: "AppRuleSpaceRow.swift"
            ).contains(
                Self.squashed("GreyOut(active: !gates.hasSpaces")
            ),
            "the Space menu no longer greys for want of a Space"
        )
    }

    /// An emptied Float row's cell is a dash, which VoiceOver
    /// reads as nothing, so the menu SPEAKS a word for it (gui.md).
    /// The Space list has no such row since #1393 retired the
    /// override tombstone.
    @Test("an emptied Float row speaks a word, not the dash")
    func tombstonesSpeak() throws {
        for (signature, file, key) in [
            (
                "var floatFacetLabel: String",
                "AppRuleFloatRow.swift", "app_rules.float.none"
            )
        ] {
            #expect(
                try body(of: signature, in: file)
                    .contains("L(\"\(key)\""),
                "\(signature) no longer speaks `\(key)`"
            )
        }
    }
}
