import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Where the dependent-row well is drawn (#4152 ▸ Ruling 11): under
/// the Fill and the Liquid Glass switch in Colors & glass, under
/// every `AutoGatedGroup` toggle, under Long swipes and under a
/// lens's Keep focus; and a disclosure's content counts as a well
/// already, so none nests inside it.
@Suite("Dependent well wiring (#4152)")
struct DependentWellWiringTests {
    private static let settings = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk/Settings/")

    private static func squashed(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: settings.appendingPathComponent(path)
        ).filter { !$0.isWhitespace }
    }

    @Test("each Glass follower sits in the well of the row above")
    @MainActor
    func glassWellParents() {
        let fill = SettingKey.kiwishelf(.fillColor)
        let master = SettingKey.colours(.liquidGlassMaster)
        let tint = SettingKey.kiwishelf(.tintHubAndPlates)
        let fade = SettingKey.kiwishelf(.fillFade)
        let sheen = SettingKey.colours(.borderSheen)
        #expect(GlassCard.wellParent(tint) == fill)
        #expect(GlassCard.wellParent(fade) == master)
        // The switch does not gate the sheen (#1644).
        #expect(GlassCard.wellParent(sheen) == nil)
        #expect(GlassCard.wellParent(master) == nil)
        // Each parent directly above its well in the census order.
        let order = ColorsRowOrder.glassRows
        for key in [tint, fade] {
            let at = order.firstIndex(of: key) ?? 0
            #expect(at > 0 && order[at - 1] == GlassCard.wellParent(key))
        }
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
        #expect(card.contains("if!Self.sitsInWell(key){"))
        #expect(card.contains("well(under:key)"))
        #expect(card.contains("letidle=leavesWellIdle(parent)"))
        #expect(card.contains("DependentWell(greyed:idle)"))
        #expect(
            card.contains(
                "NeedsCaption(text:Self.needsCaption(for:key,hasFill:"
                    + "shelf.hasFill,wellIdle:idle))"
            )
        )
        // The pointer row follows the well, never splits it off.
        let well = try #require(card.range(of: "well(under:key)"))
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
        // Its own padding would pay the inset twice.
        #expect(!drawer.contains(".padding(10)"))
    }

    @Test("Long swipes and Keep focus hold their rows in wells")
    func pageWells() throws {
        let step = try Self.squashed(
            "Components/Gestures/GestureStepLengthRow.swift"
        )
        // The well holds the control alone and is placed at the
        // gesture text edge, its row inside carrying no indent of its
        // own (#4214).
        #expect(
            step.contains(
                "DependentWell(greyed:reason!=nil,help:help){control}"
                    + ".padding(.leading,GestureListRow.textIndent)"
            )
        )
        // Once: an indent inside `control` would pay it twice.
        #expect(
            step.components(separatedBy: "GestureListRow.textIndent").count
                == 2
        )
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

    /// The brace-balanced body of the closure right after `head`.
    private static func closure(of head: String, in text: String) -> String? {
        guard let at = text.range(of: head) else { return nil }
        let chars = Array(text)
        var cursor = text.distance(from: text.startIndex, to: at.upperBound)
        return SourceScan.balanced(chars, from: &cursor, open: "{", close: "}")
    }
}
