import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Where the dependent-row well is drawn (#4152 ▸ Ruling 11): under
/// the Fill and the Liquid Glass switch in Colors & glass, under
/// every `AutoGatedGroup` toggle, under Long swipes, under a lens's
/// Keep focus and under the sync folder; and a disclosure's content
/// counts as a well already, so none nests inside it.
@Suite("Dependent well wiring (#4152)")
struct DependentWellWiringTests {
    private static let settings = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk/Settings/")

    private static func squashed(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: settings.appendingPathComponent(path)
        ).filter { !$0.isWhitespace }
    }

    @Test("the fade names the Fill only while it has no colour")
    @MainActor
    func fadeNeedsTheFill() {
        LocalizationManager.shared.select("en")
        let fade = SettingKey.kiwishelf(.fillFade)
        let tint = SettingKey.kiwishelf(.tintHubAndPlates)
        #expect(
            GlassCard.needsCaption(for: fade, hasFill: false, wellIdle: false)
                == "Needs a Fill color"
        )
        #expect(
            GlassCard.needsCaption(for: fade, hasFill: true, wellIdle: false)
                == nil
        )
        // One wait at a time: the switch off names nothing more.
        #expect(
            GlassCard.needsCaption(for: fade, hasFill: false, wellIdle: true)
                == nil
        )
        // The tint's one wait is its well's parent: no caption.
        #expect(
            GlassCard.needsCaption(for: tint, hasFill: false, wellIdle: false)
                == nil
        )
    }

    @Test("the card draws the wells and the caption")
    func glassCardDrawsTheWells() throws {
        let card = try Self.squashed("Components/Looks/GlassCard.swift")
        #expect(card.contains("ForEach(SettingWells.groups(Self.rows),"))
        #expect(card.contains("letidle=leavesWellIdle(group.head)"))
        #expect(card.contains("DependentWell(greyed:idle)"))
        #expect(
            card.contains(
                "NeedsCaption(text:Self.needsCaption(for:key,hasFill:"
                    + "shelf.hasFill,wellIdle:idle))"
            )
        )
        // The pointer row follows the well, never splits it off.
        let well = try #require(card.range(of: "well(group)"))
        let pointer = try #require(card.range(of: "GlassSystemPointer()"))
        #expect(well.lowerBound < pointer.lowerBound)
        #expect(card.contains("case.kiwishelf(.fillColor):!shelf.hasFill"))
        #expect(
            card.contains(
                "case.colours(.liquidGlassMaster):switchOff||greyed(parent)"
            )
        )
    }

    @Test("the plate stays while the rows grey")
    func plateOutsideTheGrey() throws {
        let well = try Self.squashed("Components/Common/DependentWell.swift")
        #expect(
            well.contains(
                "rows.modifier(GreyOut(active:greyed,help:help))"
                    + ".wellInterior()"
                    + ".frame(maxWidth:.infinity,alignment:.leading)"
                    + ".background(plate)"
            )
        )
        #expect(!well.contains(".background(plate).modifier(GreyOut"))
    }

    @Test("override chrome narrows the column it inherits")
    func overrideNarrowsRelatively() throws {
        let chrome = try Self.squashed(
            "Components/SpaceOverrides/OverrideControls.swift"
        )
        let relative = "overrideLabelColumn(in:labelColumn)"
        #expect(chrome.components(separatedBy: relative).count == 3)
    }

    @Test("an auto toggle's rows sit in a well")
    func autoGatedGroupDrawsAWell() throws {
        let group = try Self.squashed("Components/Common/AutoGatedGroup.swift")
        #expect(
            group.contains(
                "DependentWell(greyed:gatedIsInert??isOn,help:gatedHelp){"
                    + "gated}"
            )
        )
    }

    @Test("a disclosure's content counts as a well")
    func disclosureIsAWell() throws {
        let drawer = try Self.squashed(
            "Components/Common/SettingsDisclosure.swift"
        )
        #expect(
            drawer.contains(
                "VStack(alignment:.leading,spacing:8){content()}"
                    + ".wellInterior()"
            )
        )
        // Inside a well it is on a plate already (#4608).
        #expect(
            drawer.contains(
                "ifinsideWell,chrome==.attached{"
                    + "VStack(alignment:.leading,spacing:8){content()}"
                    + ".frame(maxWidth:.infinity,alignment:.leading)}"
            )
        )
        // Its own padding would pay the inset twice.
        #expect(!drawer.contains(".padding(10)"))
    }

    @Test("Long swipes and Keep focus hold their rows in wells")
    func pageWells() throws {
        let step = try Self.squashed(
            "Components/Gestures/GestureTrackpadFoot.swift"
        )
        // The well holds the control alone and is placed at the
        // gesture text edge, its row inside carrying no indent of its
        // own (#4214).
        #expect(
            step.contains(
                "DependentWell(greyed:reason!=nil,help:help(reason)){"
                    + "ForEach(group.well,id:\\.id){row($0)}}"
                    + ".padding(.leading,GestureListRow.textIndent)"
            )
        )
        // An indent inside the row would pay it twice.
        let row = try Self.squashed(
            "Components/Gestures/GestureStepLengthRow.swift"
        )
        #expect(!row.contains("GestureListRow.textIndent"))
        let lens = try Self.squashed(
            "Components/KiwiVision/KiwiVisionLensOtherAppsCard.swift"
        )
        let well = "DependentWell(greyed:!lens.keepFocus)"
        // Both rows open the well and the caption sits inside it
        // (#4214). Trade: a row added between the two reds.
        let interior = try #require(Self.closure(of: well, in: lens))
        #expect(interior.hasPrefix("delayRowreminderRow"))
        #expect(
            interior.contains(
                "iflens.keepFocus,lens.clearDelay<=0{NeedsCaption("
                    + "text:KiwiVisionLensWords.needsDelay)}"
            )
        )
    }

    /// The switch and Compare and Copy both need a folder; how the
    /// folder stands is its own line, outside the grey.
    @Test("the sync folder's well holds the switch and the button")
    func syncWell() throws {
        let row = try Self.squashed(
            "Components/General/SyncAcrossMacsRow.swift"
        )
        let head =
            "{picker}standingDependentWell(greyed:folder==nil,"
            + "help:SyncText.noFolderCaption)"
        let well = try #require(Self.closure(of: head, in: row))
        #expect(
            well.hasPrefix(
                "ToggleRow(label:SyncText.follow,isOn:followsBinding)"
            )
        )
        #expect(
            well.hasSuffix(
                "Button(SyncText.compare,action:compare)"
                    + ".settingsActionButton().disabled(refusal!=nil)"
            )
        )
    }

    /// The brace-balanced body of the closure right after `head`.
    private static func closure(of head: String, in text: String) -> String? {
        guard let at = text.range(of: head) else { return nil }
        let chars = Array(text)
        var cursor = text.distance(from: text.startIndex, to: at.upperBound)
        return SourceScan.balanced(chars, from: &cursor, open: "{", close: "}")
    }
}
