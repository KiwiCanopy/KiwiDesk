import Foundation

/// `focus_space` and the switch it shares with the ⌃⌥⌘ + scroll
/// Space step (#1519).
extension KiwiCore {
    func focusSpace(
        _ args: [JSONValue]
    ) -> CommandResponse {
        guard let raw = args.first?.stringValue else {
            return .fail("expected space id")
        }
        switchSpace(to: SpaceID(raw), warp: true)
        return .ok()
    }

    /// `focus_space`'s switch. `warp: false` is a pointer gesture's
    /// (#1519): the pointer stays where the hand holds it. `step` is
    /// a Space step's direction, which the slide plays (#2592), and
    /// `scrolled` says the gesture made it (#2971). `alsoShowing`
    /// are Spaces of other areas `focus_spaces` shows in the same
    /// pass (#3821); one on no connected area, or whose area the
    /// pass already shows, the target's included, is skipped, so
    /// none can take the focus. A switch that leaves the active
    /// Space and every area's shown Space as they were emits no
    /// `space_change` (#3845); the rest of it runs all the same.
    func switchSpace(
        to space: SpaceID,
        warp: Bool,
        step: Int? = nil,
        scrolled: Bool = false,
        alsoShowing: [SpaceID] = []
    ) {
        // Who is frontmost BEFORE the switch: the settle uses it
        // to tell "the handoff's activate never landed" (#463)
        // apart from "the user moved on since".
        let priorFrontmost = frontmostPIDProvider?()
        let priorScreen = focusedScreen
        tiler.meter.noteSpaceSwitch()  // #1508
        // Ahead of `ensureSpace`, which activates a first Space (#3845).
        let prior = shownSpaces
        let slide = recordingSwitch {
            // A first visit to an undeclared id gets its screen ahead
            // of the slide's read, so it slides too (#1994), pinned
            // where it was made (#3805).
            ensureCommandSpace(space, layout: nil)
            placeNewSpace(space, origin: .act(in: nil))
            let slide = spaceSlideIntent(
                to: space,
                step: step,
                scrolled: scrolled
            )
            showSwitched(space, beside: alsoShowing)
            return slide
        }
        // Its retile settles no lineup: the tail below does, so
        // `lineup_change` follows `space_change` (#3821).
        holdingLineupSettle {
            logSpaceContents(space)
            spaceSwitchRetile(asSwitch: true, slide: slide)
            // Floats and sticky windows come back above the
            // tiled plane, then real (AX) focus lands on the
            // space's last focused window — otherwise keystrokes
            // keep going to a window that is now stashed
            // offscreen (#412 QA: without the raise, a restored
            // float sat buried behind full-frame tiled windows).
            // Warp at INTENT time: the deferred re-assert runs
            // under the z-order counter, where warps are swallowed
            // — and the forced retile above already assigned the
            // slot the warp targets. An empty Space onto another
            // screen warps too (#2548).
            let next = resolveSpaceSwitchFocusTarget()
            if warp {
                warpForSwitch(to: space, focusing: next, leaving: priorScreen)
            }
            // Decided ahead of the raises, which may move the focus.
            let handOff = next == nil ? emptySwitchHandOff() : nil
            // An older raise would lift what this switch stashed, with
            // no focus for its landing to compare (#3826).
            if next == nil { _ = stampZOrderRaise([], excluding: nil) }
            raiseFloatsAndSticky(thenFocus: next, emptyHandOff: handOff)
        }
        announceSwitch(from: prior)
        scheduleSpaceSettle(
            space,
            priorFrontmost: priorFrontmost
        )
    }

    /// The active Space and each area's shown one.
    struct ShownSpaces: Equatable {
        let active: SpaceID?
        let byArea: [PlacementID: SpaceID]
    }

    var shownSpaces: ShownSpaces {
        ShownSpaces(
            active: state.workspaces.activeSpace,
            byArea: state.workspaces.shownByPlacement
        )
    }

    /// The end of a switch: `space_change` where it changed what
    /// `prior` read before it, else the visit and the lineup alone,
    /// since a lineup can change where no Space does (#3845).
    func announceSwitch(from prior: ShownSpaces) {
        if shownSpaces != prior {
            emitSpaceChange()
        } else {
            noteSpaceVisits()
            settleLineup()
        }
    }

    /// The state write `switchSpace` and `followSwitch` share:
    /// `space` active, and each of `others` in its own area.
    func showSwitched(_ space: SpaceID, beside others: [SpaceID]) {
        state.workspaces.activate(space)
        // After the activate, so each lands in its area's shown slot
        // and only the focus area slides (#3821).
        var shown: Set<PlacementID> = Set(
            [state.workspaces.placement(of: space)].compactMap { $0 }
        )
        for other in others {
            guard let area = state.workspaces.placement(of: other),
                state.workspaces[placement: area] != nil,
                shown.insert(area).inserted
            else { continue }
            state.workspaces.show(other, on: area)
        }
    }
}
