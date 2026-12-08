import Foundation

/// Persists where the shown Spaces' scrolled runs rest (#2235,
/// #2541), the `ScrollRest` loop's twin: the layout
/// reads `Space.runHeads` and this writes back the heads the pass
/// drew, read off the engine's own record of it.
extension KiwiCore {
    /// The cover the active Space drew in the last retile, nil for
    /// a layout that scrolls no run.
    var activeRunCover: RunCover? {
        state.workspaces.activeSpace.flatMap { tiler.runCovers[$0] }
    }

    /// Writes the drawn heads and tails back. Hidden windows rest
    /// parked at the hide corner, overlapping nothing, so a scroll
    /// owes no z-order restore (#2235 ruling, 2026-10-22).
    func persistRunHeads() {
        for (id, cover) in tiler.runCovers {
            // A push's length lasts exactly while the run plans it
            // (#2709, `RunCover.Run.sized`).
            let planned = Set(cover.runs.flatMap(\.sized))
            guard let space = state.workspaces[id] else { continue }
            let sizes = space.runSizes.filter { planned.contains($0.key) }
            guard
                space.runHeads != cover.heads
                    || space.runTails != cover.tails
                    || sizes != space.runSizes
            else { continue }
            state.workspaces.withSpace(id) {
                $0.runHeads = cover.heads
                $0.runTails = cover.tails
                $0.runSizes = sizes
            }
        }
    }

    /// Every window a shown Space's run hides (#2235).
    var runHidden: Set<WindowID> {
        Set(tiler.runCovers.values.flatMap { $0.behind.keys })
    }

    /// The slots a classifier reads — a geometric step, a drop
    /// target, a pile test: `calculatedFrames` without the windows
    /// a run hides, which all park at one corner and so would read
    /// as a pile there. The one door, so a new
    /// classifier cannot forget the filter. The slots are fresh,
    /// the hidden set the last pass's: between a membership change
    /// and its retile, a window can read on the wrong side of the
    /// run for one press.
    func shownSlots() -> [WindowID: CGRect] {
        let hidden = runHidden
        return tiler.calculatedFrames(state: state).filter {
            !hidden.contains($0.key)
        }
    }

    /// Whether a focus on `id` scrolls a run: the window waits
    /// hidden in the active Space, so the run must move to show
    /// it — the one focus a Stack or Track pass answers, since
    /// focus drives the scroll (#2235 ruling).
    func focusScrollsRun(to id: WindowID) -> Bool {
        activeRunCover?.behind[id] != nil
    }

    /// Whether a focus on `id` owes a pass: a focus-driven layout
    /// always, Stack or Track where the focus scrolls a run, and any
    /// layout while a Maximize follows focus (#3063) or KiwiVision's
    /// fill stands (#3064). The commanded focus and the focus report
    /// both ask it, then `focusCrossesPlate`.
    func focusRetiles(to id: WindowID) -> Bool {
        activeSpace?.mode.isFocusDriven == true || focusScrollsRun(to: id)
            || activeSpace.map(state.maximizeFollowsFocus(on:)) == true
    }

    /// Whether a focus on `id` opens its parked window or leaves
    /// another window open over its plate (#3808): a focus that
    /// owes no other pass owes one for this. The commanded focus
    /// and the focus report ask it after their other arms.
    func focusCrossesPlate(to id: WindowID) -> Bool {
        let states = tiler.plateLedger.states
        return states[id] == .parked
            || states.contains { $0.key != id && $0.value == .opened }
    }

    /// The windows the active Space's runs and plates would park
    /// as the layout draws NOW — what a z-order restore and its gate,
    /// which judge frames computed now, leave out: parked at one
    /// corner, they read as a pile (#2235). A classifier of the
    /// last pass's slots takes `shownSlots()` instead.
    func parkedByRun(
        _ input: (space: Space, tiled: [WindowID], context: LayoutContext)
    ) -> Set<WindowID> {
        let behind =
            RunCover.of(
                space: input.space.id,
                mode: input.space.mode,
                tiled: input.tiled,
                in: input.context
            ).map { Set($0.behind.keys) } ?? []
        // A plated window parks too (#3808), and a restore must not
        // raise it.
        return behind.union(
            TilingEngine.platedParked(input, behind: behind)
        )
    }

    /// The Track frames `input` draws, less what its runs park —
    /// what a track restore and its gate judge for a pile.
    func shownTrackFrames(
        _ input: (space: Space, tiled: [WindowID], context: LayoutContext)
    ) -> [WindowID: CGRect] {
        let parked = parkedByRun(input)
        return TrackLayout().calculateGeometry(
            for: input.tiled,
            in: input.context
        ).filter { !parked.contains($0.key) }
    }
}
