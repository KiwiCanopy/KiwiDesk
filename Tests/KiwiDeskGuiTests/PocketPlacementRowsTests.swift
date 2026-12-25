import Foundation
import Testing

@testable import KiwiDesk

/// The Pocket's own card (#4152 ▸ lane 6): the rows that hold on
/// every screen, in the census order, the position's rule shown under
/// it while the Pocket shares a bar's edge and in its `?` otherwise
/// (#3401). Source needles, whitespace stripped; off the main actor.
@Suite("Pocket placement rows (#3401)")
struct PocketPlacementRowsTests {
    private static let bars = "Sources/KiwiDesk/Settings/Components/Bars/"

    private func source(_ file: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(Self.bars + file)
        return try SourceScan.strippedSource(at: url)
            .filter { !$0.isWhitespace }
    }

    /// `text` from `start` to the next `end`, or "".
    private func span(_ text: String, from start: String, to end: String)
        -> String
    {
        guard let open = text.range(of: start),
            let close = text.range(
                of: end,
                range: open.upperBound..<text.endIndex
            )
        else { return "" }
        return String(text[open.lowerBound..<close.upperBound])
    }

    @Test("the card draws its rows in the census order")
    func cardFollowsTheOrder() throws {
        let card = try source("PocketCard.swift")
        #expect(
            card.contains(
                "ForEach(BarsRowOrder.pocket,id:\\.id){row(for:$0)}"
            )
        )
        for key in ["pocketVisibility", "pocketDragReveal", "pocketPosition"] {
            #expect(card.contains("case.kiwishelf(.\(key)):"))
        }
        // Its edge is Each bar and Pocket's, which the caption names.
        #expect(!card.contains("barEdge("))
        #expect(!card.contains("screenEdge("))
        #expect(card.contains("positionRowedgeReferenceifnoteShown{"))
    }

    @Test("the rule shows under the row only while it applies")
    func noteFollowsTheVerdict() throws {
        let card = try source("PocketCard.swift")
        #expect(
            card.contains(
                "varnoteShown:Bool{"
                    + "model.config.settings.pocketSharesABarEdge}"
            )
        )
        #expect(card.contains("ifnoteShown{BarNote(text:Self.positionNote)}"))
        #expect(card.contains("help:noteShown?nil:Self.positionNote"))
    }

    @Test("the position slider marks no middle")
    func sliderHasNoOrigin() throws {
        let pocket = try source("PocketCard.swift")
        let slider = span(pocket, from: "SettingsSlider(", to: "ends:")
        #expect(!slider.isEmpty)
        #expect(!slider.contains("origin:"))
    }
}
