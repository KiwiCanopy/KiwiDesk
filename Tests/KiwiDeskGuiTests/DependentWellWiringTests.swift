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
            GlassCard.needsCaption(for: fade, hasFill: false)
                == "Needs a Fill color"
        )
        #expect(GlassCard.needsCaption(for: fade, hasFill: true) == nil)
        // The tint's one wait is its well's parent: no caption.
        #expect(GlassCard.needsCaption(for: tint, hasFill: false) == nil)
    }

    @Test("the card draws the wells and the caption")
    func glassCardDrawsTheWells() throws {
        let card = try Self.squashed("Components/Looks/GlassCard.swift")
        #expect(card.contains("if!Self.sitsInWell(key){"))
        #expect(card.contains("well(under:key)"))
        #expect(
            card.contains("DependentWell(greyed:leavesWellIdle(parent))")
        )
        #expect(
            card.contains(
                "ifletneeds=Self.needsCaption(for:key,hasFill:"
                    + "shelf.hasFill){NeedsCaption(text:needs)}"
            )
        )
        #expect(card.contains("case.kiwishelf(.fillColor):!shelf.hasFill"))
        #expect(
            card.contains(
                "case.colours(.liquidGlassMaster):switchOff||greyed(parent)"
            )
        )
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
                    + ".environment(\\.isInsideDependentWell,true)"
            )
        )
    }

    @Test("Long swipes and Keep focus hold their rows in wells")
    func pageWells() throws {
        let step = try Self.squashed(
            "Components/Gestures/GestureStepLengthRow.swift"
        )
        #expect(step.contains("DependentWell(greyed:reason!=nil,help:help){"))
        #expect(!step.contains(".padding(.leading"))
        let lens = try Self.squashed(
            "Components/KiwiVision/KiwiVisionLensOtherAppsCard.swift"
        )
        #expect(
            lens.contains(
                "DependentWell(greyed:!lens.keepFocus){delayRow"
            )
        )
        #expect(
            lens.contains(
                "iflens.keepFocus,lens.clearDelay<=0{NeedsCaption("
                    + "text:KiwiVisionLensWords.needsDelay)}"
            )
        )
    }
}
