import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Mouse & Trackpad's two pointer switches (#4152 ▸ lane 5a): hover
/// focus keeps its delay (#2379) in its options row, which greys,
/// never hides, while the switch is off; pointer follows focus has
/// no options, so its card draws no empty row.
@Suite("Pointer focus cards (#4152, #2379)")
struct PointerFocusCardsTests {
    private static func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        ).filter { !$0.isWhitespace }
    }

    @Test("hover focus hands its card the delay's row")
    func hoverCard() throws {
        let cards = try Self.source(
            "Components/Gestures/PointerFocusCards.swift"
        )
        for needle in [
            "isOn:$model.config.settings.mouse.hoverFocus,",
            "drawer:controls.hoverFocusOptions,",
            "ShortcutsGates(config:model.config)"
                + ".inertReason(for:.behaviour(.mouseHoverFocusDelay))",
            "offReason:reason==nil?nil:Self.offReason",
            "delayRow.modifier("
                + "GreyOut(active:reason!=nil,help:Self.offReason))",
            "value:$model.config.settings.mouse.hoverFocusDelayMS,"
                + "in:Self.delayRange",
        ] {
            #expect(cards.contains(needle), Comment(rawValue: needle))
        }
        #expect(!cards.contains("ifisOn{"))
    }

    @Test("the delay is out of play exactly while the switch is off")
    func delayGate() {
        var config = GuiConfig()
        let key = SettingKey.behaviour(.mouseHoverFocusDelay)
        config.settings.mouse.hoverFocus = true
        #expect(ShortcutsGates(config: config).inertReason(for: key) == nil)
        config.settings.mouse.hoverFocus = false
        #expect(
            ShortcutsGates(config: config).inertReason(for: key)
                == .hoverFocusOff
        )
    }

    @Test("a card with no options draws no row")
    func followCard() throws {
        let cards = try Self.source(
            "Components/Gestures/PointerFocusCards.swift"
        )
        let follow = try #require(
            cards.components(separatedBy: "structPointerFollowsFocusCard")
                .dropFirst().first
        )
        #expect(
            follow.contains("isOn:$model.config.settings.mouse.followsFocus)")
        )
        #expect(!follow.contains("row:"))
        let card = try Self.source("Components/Common/BehaviourCard.swift")
        #expect(card.contains("faceifletrow{optionsRow(row)}"))
        #expect(card.occurrences(of: "SettingsDisclosure(") == 1)
    }

    @Test("the shut row reads the delay, and off says what to turn on")
    @MainActor
    func words() {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        #expect(HoverFocusCard.delayText(200) == "200 ms")
        #expect(
            HoverFocusCard.offReason.contains(
                SettingsCatalog.mouseTrackpad.hoverFocus.text
            )
        )
    }

    @Test("the floor is Core's")
    @MainActor
    func floorIsCore() {
        #expect(
            HoverFocusCard.delayRange.lowerBound
                == MouseSettings.hoverFocusDelayFloorMS
        )
        var mouse = MouseSettings()
        mouse.hoverFocusDelayMS = MouseSettings.hoverFocusDelayFloorMS - 50
        #expect(
            mouse.hoverFocusDelayMS == MouseSettings.hoverFocusDelayFloorMS
        )
    }
}
