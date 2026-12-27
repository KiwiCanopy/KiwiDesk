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
        let sat = layoutArrangements()[check.space].map {
            layoutHistory.history.sits(check.space, at: $0)
        }
        onLog("space \(check.space.raw): sizes dividing no windows ended")
        state.workspaces.withSpace(check.space) {
            $0.stackWeights = ended.stackWeights
            $0.runSizes = ended.runSizes
            $0.trackWeights = ended.trackWeights
        }
        restoreSessionRatios(ended.sessionSizes.ratios, of: check.space)
        // The stored steps drop the same sizes, or the next undo
        // finds a change it never saw and clears them all.
        guard sat == true, layoutHistory.pending == nil else { return }
        layoutHistory.history.rebase { space, side in
            space == check.space
                ? self.endingEmptySizes(side, of: space) : side
        }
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

    /// Runs the checks a Desktop switch held back, and the ones the
    /// arrangement now live is owed.
    func payOwedSizeChecks() {
        if let live = liveArrangement,
            let owed = desktopMemory.owedArrangementChecks
                .removeValue(forKey: live)
        {
            desktopMemory.owedSizeChecks.formUnion(owed)
        }
        for check in desktopMemory.owedSizeChecks.sorted(by: {
            ($0.space.raw, $0.desktop ?? 0) < ($1.space.raw, $1.desktop ?? 0)
        }) {
            endEmptySizes(check)
        }
    }

    /// `window` is gone for good from `space`, on `desktop` where one
    /// is known: checks every row that counted it. An arrangement
    /// that is not live is checked when it is next applied.
    func endSizesLeft(
        by window: WindowID,
        from space: SpaceID?,
        on desktop: SkyLight.SpaceID? = nil,
        pocketedFrom pocketed: SpaceID? = nil
    ) {
        paySizesLeft(by: window, seenOn: nil)
        for left in Set([space, pocketed].compactMap { $0 }) {
            if let desktop {
                endEmptySizes(SizeCheck(space: left, desktop: desktop))
            } else {
                endEmptySizes(of: left)
            }
        }
        for (arrangement, held) in arrangementsRemembering(window)
        where arrangement != liveArrangement {
            var host = desktop
            if host == nil, let space,
                case .shown(let shown) = shownDesktop(of: space)
            {
                host = shown
            }
            desktopMemory.owedArrangementChecks[arrangement, default: []]
                .insert(SizeCheck(space: held, desktop: host))
        }
    }

    /// Ends the empty sizes of every Space whose master count `body`
    /// changes: a count can take a window's side with no departure.
    func settingMasterCount(_ body: () -> Void) {
        func counts() -> [SpaceID: Int] {
            Dictionary(
                uniqueKeysWithValues: state.workspaces.allSpaces.map {
                    (
                        $0.id,
                        tiler.settings.resolvedStack(for: $0.id).masterCount
                    )
                }
            )
        }
        let before = counts()
        body()
        for (space, count) in counts() where before[space] != count {
            endEmptySizes(of: space)
        }
    }

    /// Ends the empty sizes of the Spaces an act took a Track column
    /// from, inside the act, so its step holds them.
    func endSizesOfMergedTracks(since before: [SpaceID: SpaceArrangement]) {
        for (space, old) in before {
            guard let row = state.workspaces[space], row.mode == .track,
                row.trackBreaks.count < old.trackBreaks.count
            else { continue }
            endEmptySizes(of: space)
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
