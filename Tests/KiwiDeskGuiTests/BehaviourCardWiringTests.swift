import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A feature you switch on is a behaviour card (#4152 ▸ Ruling 9):
/// a native checkbox labelled by the card's title, its options
/// behind a disclosure row that stays live while they grey, and
/// the shut row saying what the options hold.
@Suite("Behaviour card wiring (#4152)")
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

    @Test("the face is a native checkbox named by the title")
    func faceIsACheckbox() throws {
        let card = try Self.squashed("Components/Common/BehaviourCard.swift")
        let toggle =
            "Toggle(isOn:$isOn){label}.toggleStyle(.checkbox)"
            + ".accessibilityLabel(control.text)"
            + ".accessibilityHint(summary)"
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
        let labelRun = card[label.upperBound...]
        #expect(!labelRun.contains("HelpButton("))
        // The card never greys or disables itself: its options do.
        #expect(!card.contains(".disabled("))
        #expect(!card.contains("GreyOut("))
    }

    @Test("each adopter draws the card and its options row")
    func adoptersTakeTheCard() throws {
        for (path, drawer) in [
            (
                "Components/GapsAndBorders/FocusBorderEditor.swift",
                "SettingsCatalog.gapsAndBorders.focusBorderOptions,"
            ),
            (
                "Sections/AppRulesSection+Automatic.swift",
                "SettingsCatalog.appRules.tileExceptions,"
            ),
        ] {
            let source = try Self.squashed(path)
            #expect(Self.count("BehaviourCard(", in: source) == 1, "\(path)")
            #expect(
                source.contains("SettingsDisclosure(" + drawer),
                "\(path)"
            )
            #expect(source.contains("chrome:.behaviour"), "\(path)")
        }
    }

    @Test("the options row draws its summary after its title")
    func optionsRowIsInline() throws {
        let wrapper = try Self.squashed(
            "Components/Common/SettingsDisclosure.swift"
        )
        #expect(wrapper.contains("summaryInline:chrome==.behaviour"))
    }

    @Test("the focus border's shut row names its two switches")
    @MainActor
    func focusBorderSummary() {
        LocalizationManager.shared.select("en")
        let say = FocusBorderEditor.optionsSummary
        #expect(say(true, true) == "Glow, unfocused")
        #expect(say(true, false) == "Glow")
        #expect(say(false, true) == "Unfocused")
        #expect(say(false, false) == "Off")
    }

    @Test("the exceptions row counts its Tile rules")
    @MainActor
    func exceptionCount() {
        LocalizationManager.shared.select("en")
        #expect(AutoFloatWords.exceptionCount(0) == "None")
        #expect(AutoFloatWords.exceptionCount(1) == "1 app")
        #expect(AutoFloatWords.exceptionCount(3) == "3 apps")
    }

    @Test("the exceptions open on arrival once a Tile rule exists")
    @MainActor
    func exceptionsOpenOnArrival() {
        let open = AppRulesSection.exceptionsOpen
        #expect(!open(nil, 0))
        #expect(open(nil, 2))
        // The user's own choice wins either way.
        #expect(!open(false, 2))
        #expect(open(true, 0))
    }
}
