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
    /// Nil where neither was read, as on a screen no switch filed.
    func sizesDesktop(of space: SpaceID) -> SkyLight.SpaceID? {
        if case .shown(let desktop) = shownDesktop(of: space) {
            return desktop
        }
        guard fullScreenCovers(space) else { return nil }
        return desktopMemory.tilingToggleDesktop[space] ?? nil
    }

    /// Whether `space`'s live members are its row on `desktop`. A
    /// screen no switch filed draws the Desktop-less sizes.
    private func showsRow(
        of space: SpaceID,
        on desktop: SkyLight.SpaceID?
    ) -> Bool {
        if case .shown(let shown) = shownDesktop(of: space) {
            return shown == desktop
        }
        return desktop == nil && !fullScreenCovers(space)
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
        var named = check
        named.desktop = check.desktop ?? sizesDesktop(of: check.space)
        let shown = showsRow(of: check.space, on: named.desktop)
        desktopMemory.owedSizeChecks.remove(check)
        // A full-screen Space covers a Desktop nothing named: the
        // next departure there checks it, never a Desktop shown later.
        guard shown || named.desktop != nil else { return }
        guard let space = state.workspaces[check.space] else { return }
        // Ahead of the stand-down, which reads the WindowServer.
        guard shown || !hidesUnfiled(named.desktop) else {
            desktopMemory.owedSizeChecks.insert(named)
            return
        }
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
        if shown {
            // The same row, owed with no Desktop named.
            var unnamed = named
            unnamed.desktop = nil
            desktopMemory.owedSizeChecks.remove(unnamed)
            endEmptySizes(named, of: space, members: space.windows)
            return
        }
        // On a Desktop no screen shows, every window is away but the
        // full-screen ones. The undo steps are the shown row's.
        endEmptySizes(named, of: space, members: covering, steps: false)
    }

    /// Judges `members` and the windows away from them, and writes
    /// what ended to the row, the records, the session sizes and,
    /// with `steps`, the stored undo steps.
    private func endEmptySizes(
        _ check: SizeCheck,
        of space: Space,
        members: [WindowID],
        steps: Bool = true
    ) {
        var before = SpaceArrangement(
            space,
            sessionSizes: SpaceSizing(
                key: SpaceSizing.none.key,
                ratios: sizes(of: check.space, on: check.desktop)
            )
        )
        before.windows = members
        let away = awayFromRow(check)
        let row = state.heldRow(of: before, in: check.space, away: away)
        let masters = masterCount(of: check.space)
        state.endAwayShares(
            row.ended(in: space.mode, masterCount: masters),
            of: away
        )
        let after = before.endingEmptySizes(row: row, masterCount: masters)
        let sat =
            steps && layoutHistory.pending == nil
            && layoutArrangements()[check.space].map {
                layoutHistory.history.sits(check.space, at: $0)
            } == true
        if after != before {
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
        }
        // The stored steps drop the same sizes, or the next undo
        // finds a change it never saw and clears them all. A step can
        // hold a size the live row no longer has.
        guard sat else { return }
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
        let away = awayFromRow(sizeCheck(of: space))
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

    /// Whether a check of `space`'s row waits, so its stored steps
    /// keep the sizes the live row does.
    func owesSizeCheck(of space: SpaceID) -> Bool {
        let row = sizeCheck(of: space)
        return desktopMemory.owedSizeChecks.contains {
            $0.space == space && $0.owner == row.owner
                && ($0.desktop == nil || $0.desktop == row.desktop)
        }
    }

    /// The windows away from the row `check` names. One hosted on a
    /// full-screen Space names no Desktop, so it counts.
    private func awayFromRow(_ check: SizeCheck) -> [WindowID] {
        let fullScreens =
            state.awayWindows.isEmpty
            ? []
            : Set(
                desktopMemory.topology.allSpaces()
                    .filter { !$0.isUser }.map(\.id)
            )
        return state.heldAway(
            from: check.space,
            under: check.owner,
            on: check.desktop,
            fullScreens: fullScreens
        )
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
    /// changes: a count can take a window's side with no departure. A
    /// Space held for another arrangement keeps that one's count.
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
        for (space, count) in counts()
        where before[space] != count
            && sizingOwner(of: space) == incomingArrangement
        {
            endEmptySizes(of: space)
            endOpenStepSizes(of: space)
        }
    }

    /// Ends the same sizes in the open undo step's start and the steps
    /// it follows: an undo brings no master count back, so it would
    /// return a size that still divides nothing (#4468). A live row
    /// the check left unjudged keeps its steps as they are.
    private func endOpenStepSizes(of space: SpaceID) {
        guard let start = layoutHistory.pending?.before[space],
            !owesSizeCheck(of: space),
            let live = layoutArrangements()[space]
        else { return }
        let ending = endingEmptySizes(of: space)
        guard ending(live) == live else { return }
        let sat = layoutHistory.history.sits(space, at: start)
        layoutHistory.pending?.before[space] = ending(start)
        guard sat else { return }
        layoutHistory.history.rebase { id, side in
            id == space ? ending(side) : side
        }
    }

    /// Installs an arrangement's settings, checking only the live one
    /// applied again: at a switch the rows are still the outgoing
    /// arrangement's, sized under its own master count.
    func installSettings(_ settings: TilingSettings, switching: Bool) {
        guard !switching else {
            tiler.settings = settings
            return
        }
        settingMasterCount { tiler.settings = settings }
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
