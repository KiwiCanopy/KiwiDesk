import Foundation

/// The retile behind a Space switch (#207, #1956).
///
/// State (active space, focus, bars, events) commits up front; the
/// frames then land in one instant pass. An explicit switch whose
/// `drawnSpaceTransition(for:)` is Slide plays the plate slide around
/// that pass (`prepareSpaceSlide`, `runSpaceSlide`, #1956, #2524): the
/// motion is drawn, and the windows still move once each. On Show
/// the Space — or Slide under Reduce Motion — it pays the plate
/// naming the Space instead (`paySpaceCue`, #2143).
///
/// Native macOS Space switches are untouched: AX cannot address
/// an inactive desktop's windows, so that path stays instant in
/// both directions (accepted limitation, #25/#26).
extension KiwiCore {
    /// A `.spaceSwitch` pass for a switch the user watches, else a
    /// `.reissue` one (#1488): an arriving Space must push past the
    /// "already there" tolerance, whose state frames lag behind AX
    /// echoes during rapid switching. Neither probes — it is not
    /// an apply.
    ///
    /// `slide` is the screen an EXPLICIT switch changes, read
    /// before it activated (`spaceSlideIntent`); only navigation
    /// passes one — boot, wake, a restore, a display follow and a
    /// Space moved between screens retile instantly. The 300 ms
    /// settle re-assert and the Space Bar spring switch do not
    /// route here at all.
    /// `newcomer` is a window arriving with this switch (#1599's
    /// launch follow), given the arrival's #45 start-at-target.
    ///
    /// `asSwitch` says whether this is a switch the user is
    /// watching, which the motion gate never holds (#804), or a
    /// boot, wake or sweep activation, which waits for the hand.
    /// `pass` replaces the one it picks (`followSwitch`).
    func spaceSwitchRetile(
        asSwitch: Bool,
        pass: RetilePass? = nil,
        newcomer: WindowID? = nil,
        slide: SpaceSlideIntent? = nil,
        stateChange: Set<WindowID> = []
    ) {
        // A Space switch closes an open key sequence (#1871).
        if asSwitch { closeKeySequence() }
        let run = slide.flatMap(prepareSpaceSlide)
        // A navigation that stands the slide down cuts a running
        // one; anything else is the head-of-retile check's.
        if slide != nil, run == nil { endSpaceSlide() }
        // The focused ring appears with its window, never ahead of
        // the plates lifting (#1959) — a window this switch brings
        // out of its park; one already shown keeps its ring.
        if let space = activeSpace,
            let anchor = state.focusAnchor(of: space),
            let frame = state.windows[anchor]?.frame,
            tiler.looksStashed(frame)
        {
            borders.holdArrival(of: anchor) { [weak self] in
                self?.spaceSlide.play?.liftAt
            }
        }
        let layOut = { [self] in
            retile(
                animated: false,
                pass: pass ?? (asSwitch ? .spaceSwitch : .reissue),
                newlyCreatedWindow: newcomer,
                stateChange: stateChange
            )
        }
        if asSwitch {
            tiler.motionGate.exemptingSwitch(layOut)
        } else {
            layOut()
        }
        if let run {
            runSpaceSlide(run)
        } else if let slide {
            paySpaceCue(for: slide)
        }
    }
}
