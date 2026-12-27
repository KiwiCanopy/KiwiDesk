import Foundation

/// The one door that ends a Space's hand-set sizes once they divide
/// nothing (#4236). It runs when a window leaves for good, never on
/// a layout pass: a size written on a Space with one window stands.
extension KiwiCore {
    /// `arrangement` of `space` without its empty sizes, on the
    /// Desktop its screen shows; unchanged where none is known.
    func endingEmptySizes(
        _ arrangement: SpaceArrangement,
        of space: SpaceID
    ) -> SpaceArrangement {
        guard case .shown(let desktop) = shownDesktop(of: space) else {
            return arrangement
        }
        let row = state.heldRow(
            of: arrangement,
            away: state.heldAway(from: space, on: desktop)
        )
        return arrangement.endingEmptySizes(
            row: row,
            masterCount: tiler.settings.resolvedStack(for: space).masterCount
        )
    }

    /// Ends `space`'s empty sizes. Through a Desktop switch the row
    /// holds two Desktops' windows, so the check waits for the
    /// ordinary pass after it.
    func endEmptySizes(of space: SpaceID) {
        guard let row = state.workspaces[space] else { return }
        if healStandsDown(for: row.windows) {
            desktopMemory.owedSizeChecks.insert(space)
            return
        }
        desktopMemory.owedSizeChecks.remove(space)
        let live = SpaceArrangement(
            row,
            sessionSizes: SpaceSizing(
                key: SpaceSizing.none.key,
                ratios: sessionRatios(of: space)
            )
        )
        let ended = endingEmptySizes(live, of: space)
        guard ended != live else { return }
        onLog("space \(space.raw): sizes that divide no windows ended")
        state.workspaces.withSpace(space) {
            $0.stackWeights = ended.stackWeights
            $0.runSizes = ended.runSizes
            $0.trackWeights = ended.trackWeights
        }
        restoreSessionRatios(ended.sessionSizes.ratios, of: space)
    }

    /// Runs the checks a Desktop switch held back.
    func payOwedSizeChecks() {
        for space in desktopMemory.owedSizeChecks.sorted(by: {
            $0.raw < $1.raw
        }) {
            endEmptySizes(of: space)
        }
    }
}
