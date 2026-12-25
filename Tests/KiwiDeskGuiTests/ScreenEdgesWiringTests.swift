import Foundation
import Testing

/// The per-screen wiring no behaviour suite reaches (#1948, #3612):
/// each bar's Position in Each bar and Pocket on its own bar's doors,
/// with a `?` while its screens differ.
@Suite("Per screen wiring (#1948)")
struct ScreenEdgesWiringTests {
    private func squashed(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/Bars/" + file
                )
        ).filter { !$0.isWhitespace }
    }

    @Test(
        "each bar's Position edits its own bar",
        arguments: [
            ("spaceBar", "spaceBarStyle", "SpaceBar", "screensDiffer"),
            ("appBar", "appBarStyle", "AppBar", "screensDiffer"),
            (
                "pocket", "kiwishelf.pocketEdges", "Pocket",
                "pocketScreensDiffer"
            ),
        ]
    )
    func eachRowOnItsBar(
        bar: String,
        owner: String,
        anchor: String,
        sentence: String
    ) throws {
        let card = try squashed("EachBarCard.swift")
        #expect(
            card.contains(
                "case.kiwishelf(.\(bar)Edge):edgeRow(\\.\(owner),"
                    + ".\(bar)Edge,"
                    + "differ:BarsGateHelp.\(sentence))"
                    + ".searchAnchored(SettingsCatalog.bars"
                    + ".kiwishelf\(anchor)Edge)"
            )
        )
    }

    @Test("a Position edits the picked area, else the bar")
    func positionFollowsThePick() throws {
        let card = try squashed("EachBarCard.swift")
        #expect(
            card.contains(
                "selection:scope.map{Binding(model.screenEdge(edged,on:$0))}"
                    + "??model.barEdge(edged),"
            )
        )
        // The `?` only under All screens, and only while they differ.
        #expect(
            card.contains(
                "help:scope==nil?model.screenEdgesHelp("
                    + "model.config.settings[keyPath:edged],"
                    + "differ:differ):nil,"
            )
        )
        #expect(
            card.contains("letspoken=value.block.spoken(label)")
        )
        #expect(
            card.contains(
                "status:model.followStatus(value,row:spoken)"
            )
        )
    }
}
