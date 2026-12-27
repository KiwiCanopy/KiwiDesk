import Foundation

/// A Space on one Desktop, whose hand-set sizes a departure may have
/// left empty (#4236); nil where no Desktop can be read.
struct SizeCheck: Hashable, Sendable {
    var space: SpaceID
    var desktop: SkyLight.SpaceID?
}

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

    /// Ends `space`'s empty sizes on the Desktop its screen shows.
    func endEmptySizes(of space: SpaceID) {
        guard case .shown(let desktop) = shownDesktop(of: space)
        else { return }
        endEmptySizes(SizeCheck(space: space, desktop: desktop))
    }

    /// Ends the empty sizes `check` names. Through a Desktop switch
    /// a row holds two Desktops' windows, so the check waits for the
    /// ordinary pass after it.
    func endEmptySizes(_ check: SizeCheck) {
        guard let row = state.workspaces[check.space] else { return }
        if healStandsDown(for: row.windows) {
            desktopMemory.owedSizeChecks.insert(check)
            return
        }
        desktopMemory.owedSizeChecks.remove(check)
        guard shownDesktop(of: check.space) == .shown(check.desktop) else {
            endHiddenEmptySizes(check)
            return
        }
        let live = SpaceArrangement(
            row,
            sessionSizes: SpaceSizing(
                key: SpaceSizing.none.key,
                ratios: sessionRatios(of: check.space)
            )
        )
        let ended = endingEmptySizes(live, of: check.space)
        guard ended != live else { return }
        onLog("space \(check.space.raw): sizes dividing no windows ended")
        state.workspaces.withSpace(check.space) {
            $0.stackWeights = ended.stackWeights
            $0.runSizes = ended.runSizes
            $0.trackWeights = ended.trackWeights
        }
        restoreSessionRatios(ended.sessionSizes.ratios, of: check.space)
    }

    /// The same on a Desktop no screen shows, whose windows are all
    /// away: their own shares wait on their records, so only the
    /// Space's ratios can end. A window there no Space claims may be
    /// one of them, and then nothing is judged.
    private func endHiddenEmptySizes(_ check: SizeCheck) {
        let unfiled = state.awayWindows.values.contains {
            $0.nativeSpace == check.desktop
                && state.rememberedSpace(of: $0.id) == nil
                && !state.isPocketed($0.id)
        }
        guard !unfiled else { return }
        let row = state.heldAway(from: check.space, on: check.desktop)
        let masters =
            tiler.settings.resolvedStack(for: check.space).masterCount
        endEmptySessionRatios(
            of: check.space,
            on: check.desktop,
            row: row,
            masterCount: masters
        )
    }

    /// Runs the checks a Desktop switch held back.
    func payOwedSizeChecks() {
        for check in desktopMemory.owedSizeChecks.sorted(by: {
            ($0.space.raw, $0.desktop ?? 0) < ($1.space.raw, $1.desktop ?? 0)
        }) {
            endEmptySizes(check)
        }
    }

    // MARK: - A window moved to another Desktop

    /// Notes the row `window` leaves for the Desktop `target`: it
    /// counts there until a reading shows it elsewhere.
    func noteSizesLeft(
        by window: WindowID,
        from space: SpaceID?,
        on desktop: SkyLight.SpaceID?,
        to target: SkyLight.SpaceID
    ) {
        guard let space, let desktop, desktop != target else { return }
        desktopMemory.sizesLeft[window] = SizeCheck(
            space: space,
            desktop: desktop
        )
    }

    /// Checks the row `window` left once `host` is another Desktop,
    /// or at once where it is gone (nil). A move that never landed
    /// leaves the window counted where it still is.
    func paySizesLeft(by window: WindowID, seenOn host: SkyLight.SpaceID?) {
        guard let left = desktopMemory.sizesLeft[window],
            left.desktop != host
        else { return }
        desktopMemory.sizesLeft[window] = nil
        endEmptySizes(left)
    }
}
