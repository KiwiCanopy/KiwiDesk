import Foundation
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A feature you switch on is a behaviour card (#4152 ▸ Ruling 9):
/// a native checkbox labelled by the card's title, its options
/// behind a disclosure row that stays live while they grey, and
/// the shut row saying what the options hold.
@Suite("Behaviour card wiring (#4152)", .tags(.census))
struct BehaviourCardWiringTests {
    private static let settings = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk/Settings/")

    private static func squashed(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: settings.appendingPathComponent(path)
        ).filter { !$0.isWhitespace }
    }

    private static func count(_ needle: String, in s: String) -> Int {
        s.components(separatedBy: needle).count - 1
    }

    /// Every spelling that builds a card: a call, `.init(` or an
    /// explicit generic argument, whitespace aside.
    private static func constructions(in source: String) -> Int {
        let s = source.filter { !$0.isWhitespace }
        return ["BehaviourCard(", "BehaviourCard.init(", "BehaviourCard<"]
            .map { count($0, in: s) }
            .reduce(0, +)
    }

    @Test("the face is a native checkbox named by the title")
    func faceIsACheckbox() throws {
        let card = try Self.squashed("Components/Common/BehaviourCard.swift")
        let toggle: String = [
            "Toggle(isOn:$isOn){label}.toggleStyle(.checkbox)",
            ".accessibilityLabel(control.text)",
            ".accessibilityHint(summary)",
            ".accessibilityAddTraits(.isHeader)",
        ].joined()
        #expect(Self.count(toggle, in: card) == 1)
        // The `?` and the accessory follow the toggle, never inside
        // its label, so a click on them never flips it.
        let face = try #require(card.range(of: toggle))
        let after = card[face.upperBound...]
        #expect(after.contains("HelpButton(explanation:help"))
        #expect(after.contains("accessory()"))
        let label = try #require(
            card.range(of: "privatevarlabel:someView{")
        )
        let lead = try #require(card.range(of: "privatevarlead:someView{"))
        let labelRun = card[label.upperBound..<lead.lowerBound]
        #expect(!labelRun.contains("HelpButton("))
        // The `?` sits right after the title, the accessory at the
        // trailing edge, and the summary under the line, not in it.
        #expect(!labelRun.contains("Text(summary)"))
        let line: String = [
            "HelpButton(explanation:help,subject:control.text)}",
            "Spacer(minLength:8)accessory()}",
        ].joined()
        #expect(after.contains(line))
        #expect(after.contains("Text(summary)"))
        // The card never greys or disables itself: its options do.
        #expect(!card.contains(".disabled("))
        #expect(!card.contains("GreyOut("))
    }

    @Test("the card draws its own options row")
    func cardOwnsTheRow() throws {
        let card = try Self.squashed("Components/Common/BehaviourCard.swift")
        let row: String = [
            "SettingsDisclosure(row.drawer,chrome:.behaviour,",
            "isExpanded:row.isExpanded,",
            "summary:Self.rowSummary(row.summary,",
            "isOn:isOn||row.holdsNothing))",
        ].joined()
        #expect(Self.count(row, in: card) == 1)
        // The `?` reads the one function, ungated at the site.
        let help: String = [
            "privatevarrowHelp:String?{Self.rowHelp(help:row.help,",
            "offReason:row.offReason)}",
        ].joined()
        #expect(card.contains(help))
        let site = "{ifletrowHelp{HelpButton(explanation:rowHelp"
        #expect(card.contains(site))
        // The `.behaviour` chrome is the card's alone.
        let hits = try SourceScan.censusSources(under: Self.settings)
            .filter {
                ((try? SourceScan.strippedSource(at: $0)) ?? "")
                    .filter { !$0.isWhitespace }
                    .contains("chrome:.behaviour")
            }
            .map(\.lastPathComponent)
        #expect(hits == ["BehaviourCard.swift"])
    }

    /// Every card's switch is in `SettingsSearchJoinTests`'
    /// register, so a third card cannot ship outside it.
    @Test("every card joins the switch register")
    @MainActor
    func everyCardIsRegistered() throws {
        let adopters = try SourceScan.censusSources(under: Self.settings)
            .filter { $0.lastPathComponent != "BehaviourCard.swift" }
            .map { try SourceScan.strippedSource(at: $0) }
            .map { Self.constructions(in: $0) }
            .reduce(0, +)
        #expect(adopters > 0)
        #expect(adopters == SettingsSearchJoinTests.cardSwitches.count)
    }

    @Test("each adopter hands the card its row's facts")
    func adoptersHandTheRow() throws {
        let border = try Self.squashed(
            "Components/GapsAndBorders/FocusBorderEditor.swift"
        )
        let borderRow: String = [
            "row:.init(drawer:SettingsCatalog.gapsAndBorders",
            ".focusBorderOptions,summary:optionsSummary.text,",
            "holdsNothing:optionsSummary.holdsNothing,",
            "offReason:blockReason.map(GapsBordersGateHelp.sentence))",
        ].joined()
        #expect(Self.count("BehaviourCard(", in: border) == 1)
        #expect(border.contains(borderRow))
        let auto = try Self.squashed(
            "Sections/AppRulesSection+Automatic.swift"
        )
        let autoRow: String = [
            "row:.init(drawer:SettingsCatalog.appRules.tileExceptions,",
            "summary:AutoFloatWords.exceptionCount(tileApps.count),",
            "isExpanded:tileExceptionsExpansion,",
            "holdsNothing:tileApps.isEmpty,",
            "help:AutoFloatWords.tileHelp,",
            "offReason:automaticOn?nil:AutoFloatWords.offNote)",
        ].joined()
        // Latched on arrival, from the resolver.
        let latch: String = [
            ".onAppear{latchExceptions(keepingChoice:true)}",
            ".onChange(of:model.editingProfile??model.activeProfile){",
            "latchExceptions(keepingChoice:false)}",
        ].joined()
        #expect(Self.count("BehaviourCard(", in: auto) == 1)
        #expect(auto.contains(autoRow))
        #expect(auto.contains(latch))
        let latchBody: String = [
            "tileExceptionsOpen=Self.latched(current:tileExceptionsOpen,",
            "keepingChoice:keepingChoice,hasTileRules:!tileApps.isEmpty)",
        ].joined()
        #expect(auto.contains(latchBody))
        // The binding reads the same latch it starts from.
        let getter: String = [
            "get:{Self.exceptionsOpen(chosen:tileExceptionsOpen,",
            "hasTileRules:!tileApps.isEmpty)}",
        ].joined()
        #expect(auto.contains(getter))
    }

    @Test("the options row draws its summary after its title")
    func optionsRowIsInline() throws {
        let wrapper = try Self.squashed(
            "Components/Common/SettingsDisclosure.swift"
        )
        #expect(wrapper.contains("summaryInline:chrome==.behaviour"))
    }

    @Test("a shut row says its values wait while the feature is off")
    @MainActor
    func idleSummary() {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        typealias Card = BehaviourCard<
            EmptyView, SettingsNoChildren, EmptyView
        >
        #expect(Card.rowSummary("Glow", isOn: true) == "Glow")
        #expect(
            Card.rowSummary("Glow", isOn: false)
                == "Glow (not in effect)"
        )
    }

    @Test("the focus border's shut row names its two switches")
    @MainActor
    func focusBorderSummary() {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        let say = FocusBorderEditor.optionsSummary
        let rows = [
            say(true, true), say(true, false),
            say(false, true), say(false, false),
        ]
        let texts = rows.map(\.text)
        let idle = rows.map(\.holdsNothing)
        #expect(texts == ["Glow, unfocused", "Glow", "Unfocused", "Off"])
        #expect(idle == [false, false, false, true])
    }

    @Test("the Tile instead row counts its rules, count last")
    @MainActor
    func exceptionCount() {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        #expect(AutoFloatWords.exceptionCount(0) == "None")
        #expect(AutoFloatWords.exceptionCount(1) == "Apps: 1")
        #expect(AutoFloatWords.exceptionCount(3) == "Apps: 3")
    }

    @Test("Tile instead opens on arrival once a Tile rule exists")
    @MainActor
    func exceptionsOpenOnArrival() {
        let open = AppRulesSection.exceptionsOpen
        #expect(!open(nil, false))
        #expect(open(nil, true))
        // The user's own choice wins either way.
        #expect(!open(false, true))
        #expect(open(true, false))
        // Arrival keeps the choice; another profile drops it.
        let latch = AppRulesSection.latched
        #expect(latch(true, true, false))
        #expect(!latch(true, false, false))
        #expect(latch(false, false, true))
        #expect(!latch(false, true, true))
    }

    @Test("the reason shows exactly as the adopter hands it")
    @MainActor
    func reasonIsUngated() {
        let help = BehaviourCard<EmptyView, Never, EmptyView>.rowHelp
        #expect(help(nil, nil) == nil)
        #expect(help(nil, "R") == "R")
        #expect(help("H", nil) == "H")
        #expect(help("H", "R") == "H\n\nR")
    }
}
