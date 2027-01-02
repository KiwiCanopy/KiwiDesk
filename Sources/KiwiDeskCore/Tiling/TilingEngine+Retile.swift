import AppKit
import CoreGraphics

/// The layout pass (`retile`), split from `TilingEngine.swift` at
/// the §2.1 ceiling.
extension TilingEngine {
    /// Recomputes and applies the active space's layout.
    /// `animated: false` snaps windows to their targets in
    /// one frame-set each (Space switches).
    ///
    /// `pass` (#1488): `.reissue` and `.apply` skip the "already
    /// there" tolerance check and (re)issue every layout frame, and
    /// `.spaceSwitch` those of the Spaces that came into view — a
    /// switch needs that, since the check reads state frames whose
    /// AX echoes lag during rapid switching and strand windows
    /// mid-transition — and `.apply` alone probes
    /// past corroborated bounds once (#1055). The parks they
    /// force are only the ones `StashDepartures` owes (#1508).
    ///
    /// `sizing` is the caller's promise about how every window in
    /// this pass gets its size (#593); promising them all
    /// spring-sized lets a shrinking pane slide its shared edge
    /// instead of snapping. It rides the layout loop only: the
    /// stash park and the float restore below place windows that
    /// sit *outside* the layout, and a promise about the layout
    /// cannot extend to them.
    /// `stateChange` is the one window changing state (#2676): it
    /// follows `on_state_change`, springs its size where no
    /// newcomer shares the pass, and its park and stash return
    /// slide.
    /// `latestWins` is `KiwiCore.retile`'s, on the layout loop's
    /// instant writes only (#3997).
    public func retile(
        state: StateCoordinator,
        animated: Bool = true,
        pass: RetilePass = .event,
        newlyCreatedWindow: WindowID? = nil,
        sizing: BatchSizing = .mayInstantSize,
        stateChange: Set<WindowID> = [],
        userResized: Set<WindowID> = [],
        latestWins: Bool = false
    ) {
        guard
            let screen = ScreenList.mainOrFirst
        else { return }
        // An apply probes past bounds once; the one door (#1055).
        withForcedPass(pass.probes) {
            // The issued set, not the slots (#934), recording what
            // the pass draws (#2235, #4001).
            runCovers = [:]
            cellPlates = [:]
            let frames = placedFrames(state: state, recording: true)
            // The #45 invariant, enforced here because the routing
            // guard counts occurrences, not combinations: a newcomer
            // IS an instant size, so no promise survives one.
            let promised: BatchSizing =
                newlyCreatedWindow == nil ? sizing : .mayInstantSize
            stateChangeWindows = stateChange.subtracting(
                newlyCreatedWindow.map { [$0] } ?? []
            )
            stateChangeSprings = newlyCreatedWindow == nil
            defer { stateChangeWindows = [] }
            userResizedWindows = userResized
            defer { userResizedWindows = [] }

            let settled = settledSpaces(state: state, pass: pass)
            for (id, target) in frames {
                // A window in an active drag keeps its user-driven
                // frame: the pointer owns it. Reframing it here would
                // yank it to its computed slot mid-drag — a Space Bar
                // spring retiles the target's OTHER windows but must
                // leave the dragged one under the cursor (#372). Its
                // real placement happens at drop, once the exemption
                // clears.
                if id == dragExemptWindow { continue }
                issueLayoutFrame(
                    id,
                    target: target,
                    state: state,
                    pass: pass,
                    reissues: pass.reissues
                        && (id == newlyCreatedWindow
                            // It follows the focus from one shown
                            // Space to another, so none spares it.
                            || state.windows[id]?.stickyScope == .global
                            || !(state.workspaces.space(of: id)
                                .map(settled.contains) ?? false)),
                    animated: animated,
                    isNew: id == newlyCreatedWindow,
                    sizing: promised,
                    latestWins: latestWins
                )
            }
            stashInactive(
                state: state,
                fallback: screen,
                forcesDepartures: pass.reissues
            )
            restoreStashed(state: state, frames: frames)
        }
    }

    /// Files the Spaces shown now and answers the ones `pass` leaves
    /// to the tolerance: on a Space switch those that stayed in place,
    /// on any other pass none.
    private func settledSpaces(
        state: StateCoordinator,
        pass: RetilePass
    ) -> Set<SpaceID> {
        let spaces = state.workspaces
        var shown: [SpaceID: PlacementID?] = [:]
        for space in spaces.visibleSpaces {
            shown.updateValue(spaces.placement(of: space), forKey: space)
        }
        let settled = spaceArrivals.pass(
            shown: shown,
            reissuing: pass.reissues,
            switching: motionGate.isSwitching
        )
        return pass == .spaceSwitch ? settled : []
    }
}
