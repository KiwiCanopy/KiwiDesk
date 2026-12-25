import Foundation
import Testing

@testable import KiwiDesk

/// The key sequence tree's columns (#3425, #4152 ▸ lane 5c): every
/// level steps in 24 pt with its rail centred in the step; past
/// `indentCap` a branch's keys list flat under the shortened path; a
/// rule parts two sequences; and names give way before chords do.
/// Source needles, whitespace stripped, since a SwiftUI layout leaves
/// nothing a headless test can read.
@Suite("Key sequence indent (#3425)")
struct KeySequenceIndentTests {
    private static let dir =
        "Sources/KiwiDesk/Settings/Components/"
        + "Keybindings/Sequences/"

    private static func flat(_ path: String) throws -> String {
        let text = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(path)
        )
        .filter { !$0.isWhitespace }
        #expect(!text.isEmpty)
        return text
    }

    @Test("every level steps 24 pt, its rail centred in the step")
    @MainActor
    func evenStep() throws {
        #expect(SequenceNodeRow.step == 24)
        let keys = try Self.flat(Self.dir + "SequenceNodeRow+Keys.swift")
        // An overlay in the step, never padded beside it.
        #expect(
            keys.contains(
                "Color.clear.frame(width:Self.step).overlay{"
                    + "Self.railInk.frame(width:Self.railWidth)}"
            )
        )
        #expect(keys.contains(".frame(width:Self.step,height:Self.step)"))
    }

    @Test("past the cap a branch's keys list flat under its path")
    @MainActor
    func deepKeysFlat() throws {
        #expect(SequenceNodeRow.indentCap == 4)
        let keys = try Self.flat(Self.dir + "SequenceNodeRow+Keys.swift")
        #expect(
            keys.contains(
                "varkeysFlat:Bool{path.count-1>=Self.indentCap}"
            )
        )
        #expect(keys.contains("if!keysFlat{Color.clear"))
        #expect(keys.contains("ifkeysFlat{flatCaption}ForEach("))
        #expect(keys.contains("path:path+[step.combo],"))
        #expect(keys.contains("Text(SequencePathWords.shortened(path))"))
        #expect(
            keys.contains(
                ".help(SequencePathWords.spoken(path))"
                    + ".accessibilityLabel(SequencePathWords.spoken(path))"
            )
        )
        let card = try Self.flat(
            "Sources/KiwiDesk/Settings/Sections/KeySequencesCard.swift"
        )
        #expect(card.contains("path:[sequence.combo],"))
    }

    @Test("a rule parts two sequences, none above Add Sequence")
    func divider() throws {
        let card = try Self.flat(
            "Sources/KiwiDesk/Settings/Sections/KeySequencesCard.swift"
        )
        #expect(
            card.contains(
                "ifindex>0{SettingsTheme.hairlineSubtle.frame(height:1)"
                    + ".padding(.vertical,10)"
            )
        )
        #expect(card.occurrences(of: "hairlineSubtle") == 1)
    }

    @Test("a name gives way and the chord never does")
    func titleGivesWay() throws {
        let trigger = try Self.flat(
            Self.dir + "SequenceActionMenu+Trigger.swift"
        )
        #expect(
            trigger.contains(
                "privatevartitleText:someView{Text(title).lineLimit(1)"
                    + ".truncationMode(.tail)}"
            )
        )
        #expect(trigger.occurrences(of: "titleText") == 4)
        #expect(trigger.occurrences(of: ".help(title)") == 3)
        #expect(!trigger.contains(".fixedSize(horizontal:true"))
        let row = try Self.flat(Self.dir + "SequenceNodeRow.swift")
        #expect(
            row.contains(
                ".frame(minWidth:Self.nameMinWidth,maxWidth:.infinity)"
            )
        )
        #expect(row.contains("recorder.fixedSize().layoutPriority(1)"))
    }
}
