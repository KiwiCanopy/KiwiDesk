import Foundation

/// A Space's hand-set sizes that a departure may have left empty
/// (#4236), named the way they are filed: the arrangement they
/// belong to, the Space, and the Desktop, nil where none is known.
struct SizeCheck: Hashable, Sendable {
    var owner: HeldOrigin.Arrangement?
    var space: SpaceID
    var desktop: SkyLight.SpaceID?
}

/// The one door that ends a Space's hand-set sizes once they divide
/// nothing (#4236). It runs when a window leaves for good, never on
/// a layout pass: a size written on a Space with one window stands.
extension KiwiCore {
    /// The check of `space` under the arrangement its sizes are filed
    /// under now, on `desktop` or, where that is unknown, on its own.
    func sizeCheck(
        of space: SpaceID,
        on desktop: SkyLight.SpaceID? = nil
    ) -> SizeCheck {
        SizeCheck(
            owner: sizingOwner(of: space),
            space: space,
            desktop: desktop ?? sizesDesktop(of: space)
        )
    }

    /// The Desktop `space`'s row is on: the one its screen shows, or
    /// the last one it showed while a full-screen Space is in front.
    func sizesDesktop(of space: SpaceID) -> SkyLight.SpaceID? {
        if case .shown(let desktop) = shownDesktop(of: space) {
            return desktop
        }
        return desktopMemory.tilingToggleDesktop[space] ?? nil
    }

    /// Ends `space`'s empty sizes on the Desktop its row is on.
    func endEmptySizes(of space: SpaceID) {
        endEmptySizes(sizeCheck(of: space))
    }

    /// Ends the empty sizes `check` names, or keeps it owed: until
    /// its arrangement is live and its Space no longer held, and
    /// through a Desktop switch, when a row holds two Desktops'
    /// windows. `payOwedSizeChecks` runs it then.
    func endEmptySizes(_ check: SizeCheck) {
        guard sizingOwner(of: check.space) == check.owner,
            state.heldSpaces[check.space] == nil
        else {
            desktopMemory.owedSizeChecks.insert(check)
            return
        }
        desktopMemory.owedSizeChecks.remove(check)
        guard let space = state.workspaces[check.space] else { return }
        // A full-screen member is on no Desktop, so it says nothing
        // about a switch.
        let covering = space.windows.filter {
            state.windows[$0]?.isFullscreen == true
        }
        guard
            !healStandsDown(
                for: space.windows.filter { !covering.contains($0) }
            )
        else {
            desktopMemory.owedSizeChecks.insert(check)
            return
        }
        if shownDesktop(of: check.space) == .shown(check.desktop) {
            endEmptySizes(check, of: space, members: space.windows)
        } else if !hidesUnfiled(check.desktop) {
            // On a Desktop no screen shows, every window is away but
            // the full-screen ones.
            endEmptySizes(check, of: space, members: covering)
        }
    }

    /// Judges `members` and the windows away from them, and writes
    /// what ended to the row, the records and the session sizes.
    private func endEmptySizes(
        _ check: SizeCheck,
        of space: Space,
        members: [WindowID]
    ) {
        var before = SpaceArrangement(
            space,
            sessionSizes: SpaceSizing(
                key: SpaceSizing.none.key,
                ratios: sizes(of: check.space, on: check.desktop)
            )
        )
        before.windows = members
        let away = awayFromRow(of: check.space, on: check.desktop)
        let row = state.heldRow(of: before, in: check.space, away: away)
        let masters = masterCount(of: check.space)
        state.endAwayShares(
            row.ended(in: space.mode, masterCount: masters),
            of: away
        )
        let after = before.endingEmptySizes(row: row, masterCount: masters)
        guard after != before else { return }
        let sat = layoutArrangements()[check.space].map {
            layoutHistory.history.sits(check.space, at: $0)
        }
        onLog("space \(check.space.raw): sizes dividing no windows ended")
        state.workspaces.withSpace(check.space) {
            for id in members {
                $0.stackWeights[id] = after.stackWeights[id]
                $0.runSizes[id] = after.runSizes[id]
                $0.trackWeights[id] = after.trackWeights[id]
            }
        }
        setSizes(
            after.sessionSizes.ratios,
            of: check.space,
            on: check.desktop
        )
        // The stored steps drop the same sizes, or the next undo
        // finds a change it never saw and clears them all.
        guard sat == true, layoutHistory.pending == nil else { return }
        let ending = endingEmptySizes(of: check.space)
        layoutHistory.history.rebase { id, side in
            id == check.space ? ending(side) : side
        }
    }

    /// What ends the empty sizes of a stored arrangement of `space`,
    /// the windows away from it read once for every step.
    func endingEmptySizes(
        of space: SpaceID
    ) -> (SpaceArrangement) -> SpaceArrangement {
        let away = awayFromRow(of: space, on: sizesDesktop(of: space))
        let masters = masterCount(of: space)
        let state = state
        return { step in
            step.endingEmptySizes(
                row: state.heldRow(of: step, in: space, away: away),
                masterCount: masters
            )
        }
    }

    private func masterCount(of space: SpaceID) -> Int {
        tiler.settings.resolvedStack(for: space).masterCount
    }

    /// The windows away from `space`'s row on `desktop`. One hosted
    /// on a full-screen Space names no Desktop, so it counts.
    private func awayFromRow(
        of space: SpaceID,
        on desktop: SkyLight.SpaceID?
    ) -> [WindowID] {
        let covers =
            state.awayWindows.isEmpty
            ? []
            : Set(
                desktopMemory.topology.allSpaces()
                    .filter { !$0.isUser }.map(\.id)
            )
        return state.heldAway(from: space, on: desktop, covers: covers)
    }

    /// Whether a window on `desktop` belongs to no Space: it may be
    /// one of the row's, so nothing there is judged.
    private func hidesUnfiled(_ desktop: SkyLight.SpaceID?) -> Bool {
        state.awayWindows.values.contains {
            $0.nativeSpace == desktop
                && state.rememberedSpace(of: $0.id) == nil
                && !state.isPocketed($0.id)
        }
    }

    /// Runs the checks held back, at the pass after a Desktop switch
    /// or an apply and after each departure. One whose arrangement is
    /// not live stays owed.
    func payOwedSizeChecks() {
        for check in desktopMemory.owedSizeChecks.sorted(by: {
            ($0.space.raw, $0.desktop ?? 0) < ($1.space.raw, $1.desktop ?? 0)
        }) {
            endEmptySizes(check)
        }
    }

    /// Ends the empty sizes of every Space whose master count `body`
    /// changes: a count can take a window's side with no departure.
    func settingMasterCount(_ body: () -> Void) {
        func counts() -> [SpaceID: Int] {
            Dictionary(
                uniqueKeysWithValues: state.workspaces.allSpaces.map {
                    ($0.id, masterCount(of: $0.id))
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
}
