import Foundation
import Testing

/// The needle-pinned half of the announced-vs-declared family
/// (#812) — split from `AnnouncedValueTests` at the §2.1
/// ceiling. That suite owns the walker and the labelled census;
/// this one pins the individual seams a walker cannot reach:
/// the shared row label, the slider seam, `DropdownRow`, the
/// heading census and the save pill's
/// cancellable announcement. The docstrings on each test carry
/// their own arguments.
@Suite(.tags(.census)) struct AnnouncedValuePinTests {
    /// The row label the shared shape draws is a SIBLING of the
    /// control, and every control in that shape names itself —
    /// so the text is hidden from VoiceOver or the words arrive
    /// twice. Pinned by needle because the docstring is the
    /// only other place the decision lives.
    @Test("the shared row label is drawn, not spoken")
    func rowLabelIsHidden() throws {
        let source = try Self.source(
            "Sources/KiwiDesk/Settings/Components/Common/"
                + "SettingsRowShape.swift"
        )
        let label = try #require(
            source.range(of: "struct SettingsRowLabel")
        )
        #expect(
            source[label.lowerBound...]
                .contains(".accessibilityHidden(true)")
        )
    }

    /// `SettingsSlider` names and values its representation from
    /// its two required arguments; a bare `Slider` announces a
    /// percentage of range, the defect nineteen rows shipped.
    @Test("the slider seam names and values its representation")
    func sliderSeamAnnouncesBoth() throws {
        let source = try Self.source(
            "Sources/KiwiDesk/Settings/Components/Common/"
                + "SettingsSlider.swift"
        )
        #expect(source.contains(".accessibilityLabel(label)"))
        #expect(
            source.contains(".accessibilityValue(spokenValue)")
        )
    }

    /// `DropdownRow` names its picker and gives the choice back:
    /// `labelsHidden` drops the pop-up's AX title on device
    /// (General ▸ Language said "menu, 12 items, Deutsch" and
    /// never "Display language" — owner, #812), and a label alone
    /// would take the choice away. The walker above cannot see
    /// this one — the label lands on the `picker` parameter, not
    /// on a `Picker(` spelling — so it is pinned by needle.
    @Test("the dropdown row names its picker and states the choice")
    func dropdownRowAnnouncesBoth() throws {
        let source = try Self.source(
            "Sources/KiwiDesk/Settings/Components/Common/"
                + "DropdownRow.swift"
        )
        let row = try #require(source.range(of: "struct DropdownRow"))
        let body = source[row.lowerBound...]
        #expect(body.contains(".accessibilityLabel(label)"))
        #expect(body.contains(".accessibilityValue(spokenValue)"))
        // No nil escape (#2032): an on/off control takes
        // `ToggleRow`, so the value is a required `String`.
        #expect(body.contains("let spokenValue: String\n"))
        #expect(!body.contains("spokenValue: String?"))
    }

    /// A layer's "Applies to" is a `Button` the walker does not
    /// match, named for VoiceOver — so it gives the reading back
    /// as its value, as the App Rules column does (#2022).
    @Test("a layer's Applies to names and values itself")
    func layerReachAnnouncesBoth() throws {
        let source = try Self.source(
            "Sources/KiwiDesk/Settings/Components/Keybindings/"
                + "LayerReachControl.swift"
        )
        let control = try #require(
            source.range(of: "struct LayerReachControl")
        )
        let words = try #require(source.range(of: "enum LayerReachWords"))
        let body = source[control.lowerBound..<words.lowerBound]
        #expect(body.contains(".accessibilityLabel("))
        #expect(
            body.contains(
                ".accessibilityValue(RuleReachWords.spoken(reading))"
            )
        )
    }

    /// A title component carries `.isHeader`, so the headings
    /// rotor walks an area card by card. The scan DERIVES which
    /// files declare the trait and the map only makes silence
    /// loud (the `labelled` idiom above): a hand list per file
    /// would never learn of a fifth title component, which is
    /// exactly how Home's two labels stayed the app's only
    /// headings (architect review, 2026-08-24).
    private static let headings: [String: Int] = [
        "SettingsSection.swift": 2,
        "BehaviourCard.swift": 1,
        // The key sequence hint panel's title (#1871).
        "KeySequenceHintView.swift": 1,
        // The panel's eyebrows, through its one helper.
        "SettingsDetailPanel.swift": 1,
        // Gaps & Borders' preview groups (#2983).
        "GapsBordersPanelPreview.swift": 1,
        // Every drawer header, through the one style (#1021).
        // Fifteen of them were absent from the headings rotor —
        // the owner's "too small to read as one", on the channel
        // no number of points can answer.
        "SettingsDisclosureStyle.swift": 1,
        "SettingsHeaderBar.swift": 1,
        // #1655: the Space history group's heading.
        "SpaceHistoryRow.swift": 1,
        // #3089: the Tiling off group's heading.
        "TilingOffRows.swift": 1,
        // A lens's name and the Every lens rule (#2103 PR 7).
        "KiwiVisionLensHeader.swift": 1,
        "KiwiVisionLensPage.swift": 1,
        // A lineup card group's screen count (#3821).
        "LineupsCard.swift": 1,
        // The support strip's heading at General's foot, and the
        // sidebar's group titles (#4152).
        "HomeSupportStrip.swift": 1,
        "SettingsSidebar.swift": 1,
        // The key panel's Shortcuts section titles (#1292, #2246),
        // one heading level since the bands went.
        "ShortcutsSheetView.swift": 1,
        // The update window's title, the Highlights and Before you
        // update labels (#1542), each kind card's heading (#1849)
        // and the two update alerts' title (#3937).
        "UpdateWindowView.swift": 1,
        "UpdateNotesGroups.swift": 3,
        "UpdateAlertLayout.swift": 1,
        // The New Screen Setup window's headline (#3648).
        "NewScreenSetupView.swift": 1,
        // What's new's "Next on my list" label (#1813).
        "NextOnMyListPanel.swift": 1,
        // The in-card group heading — Mouse & trackpad (#1726),
        // General ▸ Files & Reset (#2439).
        "SettingsGroupHeading.swift": 1,
        // The tour looks step's two row headers (#1720).
        "OnboardingLooksRows.swift": 1,
        // Share current look's popover title (#1740).
        "LooksShelf+Share.swift": 1,
        // KiwiHub's View lines (#2309).
        "JumpViewSide.swift": 1,
        // Jump to window's Hidden section header (#1875).
        "JumpPanelView+List.swift": 1,
        // Compare and Copy's title and side cards, and the Sync
        // across Macs group heading in General (#2324).
        "SyncCompareSheet.swift": 1,
        "SyncSideCard.swift": 1,
        "SyncAcrossMacsRow.swift": 1,
        // The sync sheet's title and each conflict row's setting
        // name (#2450).
        "SyncReviewSheet.swift": 2,
        // The app picker's two section headers, one site (#2103).
        "AppPickerButton.swift": 1,
        // The key sequence action picker's group captions (#1871).
        "SequenceActionMenu.swift": 1,
        // The diff list's "Live, not saved" heading (#2262).
        "SettingsDiffRowsView+Live.swift": 1,
        // The Lua binding editor's title (#2688).
        "LuaBindingEditor.swift": 1,
        // Simple's title, the edited profile's name (#2737).
        "SettingsHeaderBar+Simple.swift": 1,
        // The switch-to-Shared prompt's question (#2820).
        "LookShareSheet.swift": 1,
        // KiwiHub's Desktops side: each screen row's name (#1229).
        "DesktopsSideView.swift": 1,
        // The new-layer popover's title (#3263).
        "LayerAddPopover.swift": 1,
        // A license text's title over About (#3286).
        "LicenseSheet.swift": 1,
        // Simple's Mac Checklist header, one door (#3290).
        "SimpleMacChecklist.swift": 1,
        // Each bar's name over its rows in Each bar and Pocket
        // (#3612), one site.
        "KiwiShelfCard+Each.swift": 1,
    ]

    @Test("title components are rotor headings")
    func titleComponentsAreHeadings() throws {
        var found: [String: Int] = [:]
        for url in try ChromeScanRoots.sources(from: #filePath) {
            let count = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            .occurrences(of: ".accessibilityAddTraits(.isHeader)")
            if count > 0 {
                found[url.lastPathComponent] = count
            }
        }
        #expect(
            found == Self.headings,
            Comment(
                rawValue:
                    "the heading census changed: found \(found) "
                    + "— a title lost its trait, or a new title "
                    + "component joins `headings` in the same "
                    + "change"
            )
        )
    }

    /// The census counts the helper's one trait, so it cannot see a
    /// panel eyebrow leave the helper without a trait (#2983).
    @Test("the panel's eyebrows take the one helper")
    func panelEyebrowsTakeTheHelper() throws {
        let url = try #require(
            try ChromeScanRoots.sources(from: #filePath).first {
                $0.lastPathComponent == "SettingsDetailPanel.swift"
            }
        )
        let source = try SourceScan.strippedSource(at: url)
            .filter { !$0.isWhitespace }
        #expect(source.contains("eyebrow(headerSentence)"))
        #expect(source.contains("eyebrow(L(\"panel.changed_in_draft\""))
    }

    /// The save pill's appearance announcement is cancellable —
    /// a Save inside the delay must not hear "Unsaved changes"
    /// over a clean tree (code review, 2026-08-24). A needle on
    /// the two halves the fix is made of; whether the cancel
    /// wins the race is a device fact.
    @Test("the pill announcement cancels with the pill")
    func pillAnnouncementIsCancellable() throws {
        let source = try Self.source(
            "Sources/KiwiDesk/Settings/SettingsFooter.swift"
        )
        #expect(source.contains("pendingAnnouncement?.cancel()"))
        #expect(source.contains("execute: work"))
    }

    /// A custom-drawn slider holds no keyboard focus of its own;
    /// Tab skipped every one in the tree (owner, #812). The seam
    /// re-earns the Tab stop and the arrow keys — pinned here
    /// because a source needle is all that can hold it, and a
    /// green needle says only that the modifiers are declared:
    /// whether focus lands is a device fact, verified with
    /// keyboard navigation ON.
    @Test("the slider seam holds focus and steps by arrow key")
    func sliderSeamIsKeyboardReachable() throws {
        let source = try Self.source(
            "Sources/KiwiDesk/Settings/Components/Common/"
                + "SettingsSlider.swift"
        )
        #expect(
            source.contains(
                ".focusable(isEnabled, interactions: .edit)"
            )
        )
        // The click-focus refusal (#812 session 3): focus the
        // mouse caused is handed back. The predicate moved to
        // the shared `ClickBornFocus` when a third control
        // needed it (#996) — the wiring stays here, since a
        // modifier handed the `FocusState` binding never fires.
        #expect(source.contains("ClickBornFocus.isClickBorn"))
        for key in ["leftArrow", "rightArrow", "upArrow", "downArrow"] {
            #expect(
                source.contains(".onKeyPress(.\(key))"),
                Comment(rawValue: "the slider lost its \(key) step")
            )
        }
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
