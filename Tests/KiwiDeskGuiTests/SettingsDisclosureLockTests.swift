import Foundation
import Testing

/// A drawer held open by its `locked:` (#3445): content shown, deaf
/// to a press, its chevron greyed. The minimum size per layout drawer
/// and the two gap drawers are the callers.
@Suite("Locked disclosure (#3445)")
struct SettingsDisclosureLockTests {
    private func squashed(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/" + file
                )
        ).filter { !$0.isWhitespace }
    }

    private func count(_ needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }

    @Test("a drawer held open greys its chevron")
    func lockedDrawersGreyTheirChevron() throws {
        let caller = try squashed("Layouts/MinWindowSizeRows.swift")
        #expect(count("locked:model.minSizesDiffer", in: caller) == 1)
        let gaps = try squashed("GapsAndBorders/GapsEditor.swift")
        for group in ["outer", "inner"] {
            let held = "locked:gates.followersDiffer(for:.gaps(.\(group)))"
            #expect(count(held, in: gaps) == 1, "\(group)")
        }
        let wrapper = try squashed("Common/SettingsDisclosure.swift")
        // The hop from the drawer into its style.
        #expect(
            count(
                "SettingsDisclosureStyle(summary:summary,locked:locked,",
                in: wrapper
            ) == 1
        )
        let style = try squashed("Common/SettingsDisclosureStyle.swift")
        // Held open, deaf to a press: the button is the one home.
        #expect(
            count("ifconfiguration.isExpanded||locked{", in: style) == 1
        )
        #expect(count("guard!lockedelse{return}", in: style) == 1)
        #expect(count(".allowsHitTesting(!locked)", in: style) == 1)
        // A locked chevron takes another theme ink than an open
        // one — which two is a tuning.
        let ink = try Regex(
            #"\.foregroundStyle\(locked\?SettingsTheme\.(\w+)"#
                + #":SettingsTheme\.(\w+)\)"#
        )
        let inks = style.matches(of: ink)
        #expect(inks.count == 1)
        if let arms = inks.first?.output {
            #expect(arms[1].substring != arms[2].substring)
        }
    }
}
