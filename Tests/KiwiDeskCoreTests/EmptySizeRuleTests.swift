import Foundation
import Testing

@testable import KiwiDeskCore

/// A hand-set size lasts while it divides windows (#4236): each row
/// of the issue's table, whichever window is gone.
@Suite("Hand-set sizes end once they divide nothing (#4236)")
struct EmptySizeRuleTests {
    private let ids = (1...4).map { WindowID(UInt32($0)) }

    private func arrangement(
        _ mode: LayoutMode,
        _ edit: (inout Space, inout SessionRatios) -> Void
    ) -> SpaceArrangement {
        var space = Space(id: SpaceID("1"), mode: mode, windows: ids)
        var ratios = SessionRatios()
        edit(&space, &ratios)
        var sizing = SpaceSizing.none
        sizing.ratios = ratios
        return SpaceArrangement(space, sessionSizes: sizing)
    }

    /// Every row the four windows leave with `count` of them left.
    private func rows(leaving count: Int) -> [[WindowID]] {
        (0..<(1 << ids.count)).map { mask in
            ids.indices.filter { mask & (1 << $0) != 0 }.map { ids[$0] }
        }.filter { $0.count == count }
    }

    @Test("BSP: a split ends with its owner or with its other side")
    func bspSplits() {
        let full = arrangement(.bsp) { _, ratios in
            var splits = BspSplitRatios()
            for id in ids.dropLast() {
                splits.set(0.6, of: id, sideBySide: true)
                splits.set(0.7, of: id, sideBySide: false)
            }
            ratios.bspSplits = splits
        }
        for count in 0...4 {
            for row in rows(leaving: count) {
                let left = full.endingEmptySizes(
                    row: HeldRow(windows: row),
                    masterCount: 1
                ).sessionSizes.ratios.bspSplits
                let owners = Set(row.dropLast())
                #expect(Set((left?.horizontal ?? [:]).keys) == owners)
                #expect(Set((left?.vertical ?? [:]).keys) == owners)
                #expect((left == nil) == owners.isEmpty)
            }
        }
    }

    @Test("the whole Space's sizes end at one window", arguments: 0...4)
    func wholeSpaceSizes(_ count: Int) {
        let full = arrangement(.grid) { _, ratios in
            ratios.splitRatioH = 0.6
            ratios.splitRatioV = 0.7
            ratios.slotSize = .fraction(0.4)
            ratios.gridColumnWeights = [1, 2]
            ratios.gridRowWeights = [2, 1]
        }
        for row in rows(leaving: count) {
            let left = full.endingEmptySizes(
                row: HeldRow(windows: row),
                masterCount: 1
            )
            let kept = count >= 2 ? full.sessionSizes : .none
            #expect(left.sessionSizes == kept)
        }
    }

    @Test("Stack: the master ratio ends with an empty stack")
    func masterRatio() {
        let full = arrangement(.stack) { _, ratios in
            ratios.masterRatio = 0.7
        }
        for masters in 1...3 {
            for count in 0...4 {
                for row in rows(leaving: count) {
                    let left = full.endingEmptySizes(
                        row: HeldRow(windows: row),
                        masterCount: masters
                    ).sessionSizes.ratios.masterRatio
                    #expect(left == (count > masters ? 0.7 : nil))
                }
            }
        }
    }

    @Test("Stack: a weight ends with its zone's last neighbour")
    func stackWeights() {
        let full = arrangement(.stack) { space, _ in
            for id in ids {
                space.stackWeights[id] = 1.5
                space.runSizes[id] = RunSize(share: 0.3, zone: 0)
            }
        }
        // Two masters, one window in the stack zone.
        let left = full.endingEmptySizes(
            row: HeldRow(windows: Array(ids.dropLast())),
            masterCount: 2
        )
        #expect(left.stackWeights[ids[0]] == 1.5)
        #expect(left.stackWeights[ids[1]] == 1.5)
        #expect(left.stackWeights[ids[2]] == nil)
        #expect(left.runSizes[ids[1]] != nil)
        #expect(left.runSizes[ids[2]] == nil)
    }

    @Test("Track: widths end at one track, shares at one window")
    func trackSizes() {
        let full = arrangement(.track) { space, _ in
            space.trackBreaks = [ids[0], ids[2]]
            space.trackWeights = [ids[0]: 1.5, ids[2]: 0.5]
            for id in ids { space.stackWeights[id] = 1.5 }
        }
        let two = full.endingEmptySizes(
            row: HeldRow(
                windows: Array(ids.dropLast()),
                trackBreaks: [ids[0], ids[2]]
            ),
            masterCount: 1
        )
        #expect(two.trackWeights == full.trackWeights)
        #expect(two.stackWeights[ids[0]] == 1.5)
        #expect(two.stackWeights[ids[1]] == 1.5)
        #expect(two.stackWeights[ids[2]] == nil)
        let one = full.endingEmptySizes(
            row: HeldRow(
                windows: Array(ids.prefix(2)),
                trackBreaks: [ids[0]]
            ),
            masterCount: 1
        )
        #expect(one.trackWeights == [:])
        #expect(one.stackWeights[ids[0]] == 1.5)
    }

    @Test("a full row keeps every size", arguments: LayoutMode.allCases)
    func fullRowKeepsAll(_ mode: LayoutMode) {
        // One shared column, so every scrolling share divides.
        let label = ColumnID()
        let columns = Dictionary(
            uniqueKeysWithValues: ids.map { ($0, label) }
        )
        let full = arrangement(mode) { space, ratios in
            space.sharedColumns = columns
            space.trackBreaks = [ids[0], ids[2]]
            space.trackWeights = [ids[0]: 1.5]
            space.stackWeights = [ids[3]: 1.5]
            ratios.masterRatio = 0.7
            ratios.splitRatioH = 0.6
        }
        let row = HeldRow(
            windows: ids,
            trackBreaks: [ids[0], ids[2]],
            sharedColumns: columns
        )
        #expect(full.endingEmptySizes(row: row, masterCount: 1) == full)
    }
}
