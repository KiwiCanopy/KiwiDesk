import Foundation

/// When the keyboard tap stamps key presses (#3914, owner
/// 2026-12-14): from a placement's stamp, before its frame is
/// written, a focus moment (#3859), a close that emptied the Space
/// or a hidden window's report that may run ahead of one (#3932),
/// until none is live, so typing at any other time costs nothing.
/// A tap that also serves a row stays on.
@MainActor
struct KeyStampGate {
    /// Runs `body` on the main actor after `delay` seconds; inert
    /// in `makeTestCore`.
    var schedule: (TimeInterval, @escaping @MainActor () -> Void) -> Void =
        { delay, body in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                MainActor.assumeIsolated(body)
            }
        }
    /// A lapse check is pending.
    var armed = false
}

extension KiwiCore {
    /// A placement was stamped and its frame is about to be
    /// written: the tap stamps from now. Reads no ledger, which is
    /// mid-write here.
    func placementWillWrite() {
        holdKeyStampGate()
    }

    /// Opens the gate until no placement, no focus moment of the
    /// raise hand-back (#3859) and no `emptiedSpaceGateFor` is live.
    /// Reads no ledger, so the first lapse check waits a whole ledger
    /// window whoever opened it.
    func holdKeyStampGate() {
        keys.setKeyStampGate(open: true)
        guard !keyStampGate.armed else { return }
        keyStampGate.armed = true
        keyStampGate.schedule(PlacementLedger.echoWindow) {
            [weak self] in self?.keyStampLapseCheck()
        }
    }

    /// Closes the gate once no ledger entry, focus moment or
    /// `emptiedSpaceGateFor` is live, else waits for the newest one to lapse.
    func keyStampLapseCheck() {
        let waits = [
            tiler.placements.liveFor(), anchorFocusLiveFor(),
            emptiedSpaceGateFor(),
        ]
        guard let wait = waits.compactMap({ $0 }).max() else {
            keyStampGate.armed = false
            keys.setKeyStampGate(open: false)
            return
        }
        keyStampGate.schedule(wait) { [weak self] in
            self?.keyStampLapseCheck()
        }
    }
}
