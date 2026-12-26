import Foundation
import Testing

/// What makes a lineup's drag move and a new lineup show itself
/// (#4152 ▸ lane 8): each link, cut, leaves the card drawing as
/// before.
@Suite("Lineup rows are wired to their drag and reveal (#4152)")
struct LineupRowWiringTests {
    @Test("the drag, its end and the reveal reach the rows")
    func wired() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        let needles = [
            // A drag draws and writes one screen count's rows.
            (
                "Components/Lineups/LineupsCard.swift",
                "ForEach(displayed(group.lineups),id:"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "ifnow!=.key{reorder.abandon("
            ),
            (
                "Components/Lineups/LineupRow.swift",
                "order:{model.lineupPeers(of:lineup.name)},"
                    + "write:model.reorderLineups,"
                    + "movable:canMove(-1)||canMove(1)"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                ".reorderList(reorder)"
            ),
            (
                "Components/Lineups/LineupRow.swift",
                ".reorderLift(lineup.name,in:reorder)"
            ),
            // A new lineup is shown with the cursor in its name.
            (
                "Components/Lineups/LineupsCard+Add.swift",
                "revealed=model.addLineup(made)"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "proxy.scrollTo(anchor,anchor:.center)"
                    + "returning=.row(name)"
            ),
            (
                "Components/Lineups/LineupRow.swift",
                ".rowAnchored(Self.anchor(lineup.name))"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                ".task(id:revealed){guardletrevealedelse{return}"
                    + "awaitreveal(revealed)}"
            ),
        ]
        for (file, needle) in needles {
            let source = SourceScan.stripComments(
                try String(
                    contentsOf: root.appendingPathComponent(file),
                    encoding: .utf8
                )
            )
            .split(whereSeparator: \.isWhitespace).joined()
            #expect(source.contains(needle), "\(file): \(needle)")
        }
    }
}
