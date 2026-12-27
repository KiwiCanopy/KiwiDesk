import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Every Space row carries the Customize button, with or without
/// an override anywhere (#2674, amending #2654's offer), and the
/// row's actions menu stays its second door. The button speaks
/// the count its badge draws, since VoiceOver reads the badge as
/// nothing.
@MainActor
@Suite("Space Customize button (#2674)")
struct SpaceCustomizeButtonTests {
    private func stripped(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(path)
        let raw = try String(contentsOf: url, encoding: .utf8)
        let body = SourceScan.stripComments(raw)
            .split(whereSeparator: \.isWhitespace).joined()
        #expect(!body.isEmpty)
        return body
    }

    private let customize =
        "Sources/KiwiDesk/Settings/Sections/"
        + "SpacesSection+Customize.swift"

    /// The button itself, shared with Simple's rows (#2737).
    private let button =
        "Sources/KiwiDesk/Settings/Sections/"
        + "SpaceCustomizeButton.swift"

    /// The row mounts the button unconditionally beside the layout
    /// menu, and the shared view's body draws its `Button` straight
    /// after the state reads, with no branch between.
    @Test("every row draws the button")
    func everyRowDrawsTheButton() throws {
        let cell = try stripped(customize)
        #expect(
            cell.contains(
                "funccustomizeButton(_space:SpaceID)->someView{"
                    + "SpaceCustomizeButton(model:model,space:space,"
                    + "isOpen:model.nav.openSpace==space)"
                    + "{toggleSettings(space)}"
                    + ".focused($customizeFocus,equals:space)}"
            )
        )
        let view = try stripped(button)
        #expect(
            view.contains(
                // The state, then straight to the Button: no branch
                // can sit between them and withhold it.
                "letstate=Self.state(of:space,in:model)"
                    + "Button(action:open){"
                    + "Image(systemName:\"slider.horizontal.3\")"
            )
        )
        let row = try stripped(
            "Sources/KiwiDesk/Settings/Sections/SpacesSection.swift"
        )
        // Ending at the divider bans a modifier on the call, which
        // could hide the button; it costs a reorder of the row.
        #expect(
            row.contains(
                "SpaceModeMenu(model:model,space:space,"
                    + "width:columns.menu)"
                    + ".focused($returningRow,equals:space)"
                    + "customizeButton(space)Divider()"
            )
        )
    }

    @Test("the row menu also opens and closes the settings")
    func rowMenuOpensTheEditor() throws {
        let body = try stripped(customize)
        let item: String = [
            "funccontextActions(_space:SpaceID)->someView{",
            "Button(model.nav.openSpace==space",
            "?L(\"spaces.context.hide_overrides\",\"HideOverrides\")",
            ":SpaceCustomizeButton.label(space))",
            "{toggleSettings(space)}",
        ].joined()
        #expect(body.contains(item))
    }

    /// Named, so valued in the same change (gui-layout.md ▸
    /// the keyboard path): the label replaces nothing the badge said.
    /// The chain is matched whole, up to the builder's closing
    /// brace, so a trailing modifier that hides the button reds;
    /// it costs reordering the chain, which edits this needle.
    @Test("the button is named and valued from its state")
    func buttonIsNamedAndValued() throws {
        let body = try stripped(button)
        let chain: String = [
            ".buttonStyle(.borderless)",
            ".iconHoverChip(resting:isOpen??false)",
            ".help(Self.label(space))",
            ".accessibilityLabel(Self.label(space))",
            ".accessibilityValue(",
            "Self.spokenValue(state,isOpen:isOpen))}",
        ].joined()
        #expect(body.contains(chain))
        #expect(
            body.contains("OverrideCountBadge(state:state)")
        )
    }

    /// Simple's button opens nothing in place, so it says no state.
    @Test("the spoken value says whether the settings are open")
    func spokenValueSaysOpen() {
        LocalizationManager.shared.select("en")
        func spoken(_ isOpen: Bool?) -> String {
            SpaceCustomizeButton.spokenValue(.custom(3), isOpen: isOpen)
        }
        #expect(spoken(true) == "3 custom, expanded")
        #expect(spoken(false) == "3 custom, collapsed")
        #expect(spoken(nil) == "3 custom")
    }

    @Test("the spoken value says what the badge draws")
    func spokenValueMatchesTheBadge() {
        LocalizationManager.shared.select("en")
        #expect(
            OverrideCountBadge.spokenValue(.customize) == "None"
        )
        #expect(
            OverrideCountBadge.spokenValue(.custom(3))
                == "3 custom"
        )
        #expect(
            OverrideCountBadge.spokenValue(.saved(2))
                == "2 saved — they apply when it tiles again"
        )
    }
}
