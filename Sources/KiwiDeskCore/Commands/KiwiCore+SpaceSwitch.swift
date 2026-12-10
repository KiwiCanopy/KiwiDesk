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
    /// none can take the focus.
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
        // A first visit to an undeclared id gets its screen ahead
        // of the slide's read, so it slides too (#1994), pinned where
        // it was made (#3805).
        state.workspaces.ensureSpace(space)
        placeNewSpace(space, origin: .act(in: nil))
        let slide = spaceSlideIntent(
            to: space,
            step: step,
            scrolled: scrolled
        )
        // Its retile settles no lineup: `emitSpaceChange` does, so
        // `lineup_change` follows `space_change` (#3821).
        holdingLineupSettle {
            state.workspaces.activate(space)
            // After the activate, so each lands in its area's shown slot
            // and only the focus area slides (#3821).
            var shown: Set<PlacementID> = Set(
                [state.workspaces.placement(of: space)].compactMap { $0 }
            )
            for other in alsoShowing {
                guard let area = state.workspaces.placement(of: other),
                    state.workspaces[placement: area] != nil,
                    shown.insert(area).inserted
                else { continue }
                state.workspaces.show(other, on: area)
            }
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
        emitSpaceChange()
        scheduleSpaceSettle(
            space,
            priorFrontmost: priorFrontmost
        )
    }
}
