import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Each idle Bars & Pocket row whose reason a hover alone gave says
/// what it waits on in a caption beside it (#4152 ▸ lane 6), drawn
/// under the same condition that greys the row.
@Suite("Bars rows name their wait (#4152)")
@MainActor
struct BarsNeedsTests {
    private static let bars = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk/Settings/Components/Bars")

    private static func flat(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: bars.appendingPathComponent(file)
        ).filter { !$0.isWhitespace }
    }

    @Test("each caption names the setting by its own label")
    func captionsNameTheSetting() {
        LocalizationManager.shared.select("en")
        #expect(NeedsCaption.on("Border") == "Needs Border")
        #expect(
            BarsGateHelp.needs(for: .boxedShelf)
                == "Needs Background style: Plain"
        )
        #expect(
            BarsGateHelp.needs(for: .barsSplit)
                == "Needs both bars on one edge"
        )
        // The row above says it already.
        #expect(BarsGateHelp.needs(for: .fontMissing(family: "X")) == nil)
        #expect(
            SpaceBarCard.lineupProse
                == "Needs a lineup from \(CrossReferenceRow.linkSlot)."
        )
    }

    /// One caption: the grey's flag, then what draws under it.
    private struct Wait: Sendable {
        let file: String
        let grey: String
        let caption: String
    }

    private static let border =
        #"NeedsCaption.on(L("kiwishelf.border","Border"))"#
    private static let frontApp =
        #"NeedsCaption.on(L("space_bar.show_front_app","Showfrontapp"))"#

    private static let waits: [Wait] = [
        Wait(
            file: "KiwiShelfCard+Border.swift",
            grey: "active:off,",
            caption: "ifoff{NeedsCaption(text:\(border))}"
        ),
        Wait(
            file: "KiwiShelfCard+Rows.swift",
            grey: "active:gates.boxedShelf,",
            caption: "ifgates.boxedShelf{NeedsCaption(text:"
                + "BarsGateHelp.needs(for:.boxedShelf))}"
        ),
        Wait(
            file: "KiwiShelfCard+Placement.swift",
            grey: "active:gates.bothBarsReason!=nil,",
            caption: "NeedsCaption(text:gates.bothBarsReason"
                + ".flatMap(BarsGateHelp.needs))"
        ),
        Wait(
            file: "SpaceBarCard+RowHelpers.swift",
            grey: "active:off,",
            caption: "ifoff{NeedsCaption(text:\(frontApp))}"
        ),
        Wait(
            file: "SpaceBarCard+RowHelpers.swift",
            grey: "GreyOut(active:none)",
            caption: "ifnone{CrossReferenceRow(prose:Self.lineupProse,"
        ),
    ]

    @Test("each caption shows while its row greys")
    func captionsFollowTheGrey() throws {
        for wait in Self.waits {
            let source = try Self.flat(wait.file)
            #expect(source.contains(wait.grey), "\(wait.file)")
            #expect(source.contains(wait.caption), "\(wait.caption)")
        }
    }
}
