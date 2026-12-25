import Foundation
import Testing

/// A control that is NAMED with `.accessibilityLabel` owes its
/// VALUE back with `.accessibilityValue` (#812; the rule is
/// gui-layout.md ▸ the keyboard path, and the shipped instance was the
/// App Rules facet menus, #678 turn 20a rule 3).
///
/// `.accessibilityLabel` replaces what VoiceOver derived, and
/// for a `Picker` or a `Menu` the derived announcement is the
/// current CHOICE — so the modifier that gives the control a
/// name is the one that takes its value away, and nothing looks
/// wrong on screen, where a sighted reader still sees the
/// choice. The Spaces mode picker shipped that way for its
/// whole life: "Layout mode for this Space, pop-up button", and
/// never which mode.
///
/// `AppRulesCensusRenderTests` pins the two facets by their own
/// value expressions. This suite is the general form: every
/// `Picker(` and `Menu {` under the chrome roots whose OWN
/// modifier chain carries `.accessibilityLabel(` must carry
/// `.accessibilityValue(` in the same chain. A `Toggle` is out
/// of scope on purpose — its on/off IS a value AppKit keeps
/// through a label — and a `SettingsSlider` names and values
/// itself by two required arguments, which the compiler holds.
///
/// The census below is the one copy of which controls are
/// labelled at all, held EXACTLY: a control that gains a label
/// joins it in the same change, so the scan cannot go quiet by
/// matching nothing.
///
/// Stated blind spots, deliberate: the walker matches only the
/// `Picker(` and `Menu {` spellings — a `Menu("Title") { … }`
/// string-init is invisible to it (none exists under the roots
/// today), and a label that lands on a wrapper's PARAMETER
/// (`DropdownRow`) is out of its reach, which is why that
/// wrapper is pinned by its own needle in
/// `AnnouncedValuePinTests`, its value a required `String`.
@Suite(.tags(.census)) struct AnnouncedValueTests {
    /// File basename → how many labelled pickers/menus it holds.
    private static let labelled: [String: Int] = [
        "AppRuleSpaceRow.swift": 1,
        // A Space row's scope menu (#3341).
        "AppRuleSpaceRow+Scope.swift": 1,
        "AppRuleFloatRow.swift": 1,
        // A lens app's All windows / Windows titled… menu (#2103).
        "KiwiVisionLensAppsCard.swift": 1,
        // #1393: the trash that asks where a shared rule goes.
        "AppRuleIdentity.swift": 1,
        // #2777: the pop-up and the card's picture-faced menu.
        "SpaceModeMenu.swift": 2,
        // #2737: a Space's Screen menu, named for its row.
        "SpaceScreenMenu.swift": 1,
        // #3647: a screen card's number pull-down, its face spoken.
        "ScreenNumberBadge.swift": 1,
        // #3821: a lineup's area and Focus pop-ups.
        "LineupPickers.swift": 2,
        // #1790: a temporary or held Space's greyed mode readout.
        "LiveOnlySpaceRow.swift": 1,
        "DesktopsGroup+Row.swift": 1,
        // #1609: the add pull-down names its Desktop (#1393: a
        // `NativePullDown` since).
        "DesktopsGroup+Setups.swift": 1,
        "ProfileHeader.swift": 1,
        // #4088: a profile row's Make Default menu, named for its row.
        "ProfilesSection+MakeDefaultMenu.swift": 1,
        // #1655: the Space history menu in the shortcut-row shape.
        "SpaceHistoryRow.swift": 1,
        // #2670: the Wrap focus menu, the same shape.
        "FocusWrapRow.swift": 1,
        "KeybindingAppGroup+Action.swift": 1,
        // #1209: the export row's range menu, named by the range
        // key because the button beside it names the export.
        "GeneralSection+LogExport.swift": 1,
        // #2308: What's new's release menu and the tab strip's
        // fallback, one native pop-up named by each caller (#3734).
        "UpdatePopUp.swift": 1,
        // #2544: a Lua binding's shortcut group menu, named for its
        // row.
        "ShortcutGroupField.swift": 1,
        // #3062: a Maximize table cell's From pop-up, named for its
        // column and screen shape. Its share pop-up is a button
        // opening its own menu since #3488, out of this census.
        "MaximizeShapeRow.swift": 1,
        // #2614: a recorder's Sides menu, named for its row.
        "KeyRecorderField+Sides.swift": 1,
        // #3281: Natural scrolling's pop-up, named for its card, and
        // the gesture pop-up's own face, named "Gesture".
        "GestureListCard+Natural.swift": 1,
        "GestureListRow+Gesture.swift": 1,
        // #3644: a Space chip's Screen pull-down in the New Screen
        // Setup window, named for its Space.
        "NewScreenSetupSpaceChip.swift": 1,
        // KiwiHub's Clipboard side: its date chip (#4167).
        "ClipboardChips.swift": 1,
    ]

    @Test("a named picker or menu gives its value back")
    func namedControlsStateTheirValue() throws {
        var found: [String: Int] = [:]
        for url in try ChromeScanRoots.sources(from: #filePath) {
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            for chain in Self.controlChains(in: source)
            where chain.contains(".accessibilityLabel(") {
                found[url.lastPathComponent, default: 0] += 1
                #expect(
                    chain.contains(".accessibilityValue("),
                    Comment(
                        rawValue:
                            "\(url.lastPathComponent): a Picker "
                            + "or Menu named with "
                            + ".accessibilityLabel no longer "
                            + "announces its choice — the label "
                            + "replaced it; give the value back "
                            + "with .accessibilityValue in the "
                            + "same chain"
                    )
                )
            }
        }
        #expect(
            found == Self.labelled,
            Comment(
                rawValue:
                    "the census of labelled pickers/menus "
                    + "changed: found \(found) — update "
                    + "`labelled` in the same change, so the "
                    + "scan stays proven to see every site"
            )
        )
    }

    // MARK: - Walker

    /// Every `Picker(…)` / `Menu {…}` in `source`, each as the
    /// text of its OWN trailing modifier chain: the call, its
    /// closures, then every `.modifier(…)` / `.modifier {…}`
    /// that follows without a break. A modifier on an enclosing
    /// container is not the control's and is not returned.
    static func controlChains(in source: String) -> [String] {
        let text = Array(source)
        var chains: [String] = []
        let controls: [(String, Character)] = [
            ("Picker", "("), ("Menu", "{"), ("NativePullDown", "("),
        ]
        for (needle, opener) in controls {
            var cursor = 0
            while let start = Self.find(
                needle,
                in: text,
                from: cursor
            ) {
                var i = start + needle.count
                // The call's own argument list and closures.
                guard Self.skipRun(text, &i, opener: opener)
                else {
                    cursor = i
                    continue
                }
                while Self.skipTrailingClosure(text, &i) {}
                // Then the modifier chain, one `.name(…) {…}`
                // at a time.
                let chainStart = i
                while Self.skipModifier(text, &i) {}
                chains.append(String(text[chainStart..<i]))
                cursor = i
            }
        }
        return chains
    }

    /// `needle` as a whole identifier: not preceded by an
    /// identifier character (`SegmentedPicker(` is not a
    /// `Picker(`), and immediately followed by the opener.
    private static func find(
        _ needle: String,
        in text: [Character],
        from cursor: Int
    ) -> Int? {
        let word = Array(needle)
        var i = cursor
        while i + word.count < text.count {
            if text[i..<i + word.count].elementsEqual(word),
                i == 0 || !SourceScan.isIdentifier(text[i - 1], orDot: false),
                !SourceScan.isIdentifier(text[i + word.count], orDot: false)
            {
                return i
            }
            i += 1
        }
        return nil
    }

    /// Skips whitespace then one balanced run opened by
    /// `opener`; false (cursor untouched) when none follows.
    private static func skipRun(
        _ text: [Character],
        _ i: inout Int,
        opener: Character
    ) -> Bool {
        let close: Character = opener == "(" ? ")" : "}"
        var probe = i
        while probe < text.count, text[probe].isWhitespace {
            probe += 1
        }
        guard probe < text.count, text[probe] == opener,
            SourceScan.balanced(
                text,
                from: &probe,
                open: opener,
                close: close
            ) != nil
        else { return false }
        i = probe
        return true
    }

    /// Skips one trailing closure, bare (`{…}`) or labelled
    /// (`label: {…}` — a `Menu`'s label is one); false when
    /// none follows.
    private static func skipTrailingClosure(
        _ text: [Character],
        _ i: inout Int
    ) -> Bool {
        if Self.skipRun(text, &i, opener: "{") { return true }
        var probe = i
        while probe < text.count, text[probe].isWhitespace {
            probe += 1
        }
        guard probe < text.count,
            SourceScan.isIdentifier(text[probe], orDot: false)
        else { return false }
        while probe < text.count,
            SourceScan.isIdentifier(text[probe], orDot: false)
        {
            probe += 1
        }
        guard probe < text.count, text[probe] == ":" else {
            return false
        }
        probe += 1
        guard Self.skipRun(text, &probe, opener: "{") else {
            return false
        }
        i = probe
        return true
    }

    /// Skips one `.identifier` plus any `(…)` and `{…}` runs
    /// attached to it; false at the end of the chain.
    private static func skipModifier(
        _ text: [Character],
        _ i: inout Int
    ) -> Bool {
        var probe = i
        while probe < text.count, text[probe].isWhitespace {
            probe += 1
        }
        guard probe < text.count, text[probe] == "." else {
            return false
        }
        probe += 1
        guard probe < text.count,
            SourceScan.isIdentifier(text[probe], orDot: false)
        else { return false }
        while probe < text.count,
            SourceScan.isIdentifier(text[probe], orDot: false)
        {
            probe += 1
        }
        i = probe
        while Self.skipRun(text, &i, opener: "(")
            || Self.skipRun(text, &i, opener: "{")
        {}
        return true
    }

    private static func source(_ path: String) throws -> String {
        SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(path),
                encoding: .utf8
            )
        )
    }
}
