import Foundation

/// When the keyboard tap stamps key presses (#3914, owner
/// 2026-12-14): from a placement's stamp, before its frame is
/// written, until the placement ledger holds no live entry, so
/// typing at any other time costs nothing. A tap that also serves
/// a row stays on.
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
        keys.setKeyStampGate(open: true)
        guard !keyStampGate.armed else { return }
        keyStampGate.armed = true
        keyStampGate.schedule(PlacementLedger.echoWindow) {
            [weak self] in self?.keyStampLapseCheck()
        }
    }

    /// Closes the gate once no ledger entry is live, else waits
    /// for the newest one to lapse.
    func keyStampLapseCheck() {
        guard let latest = tiler.placements.latestLiveStamp() else {
            keyStampGate.armed = false
            keys.setKeyStampGate(open: false)
            return
        }
        let wait =
            latest + PlacementLedger.echoWindow - tiler.placements.clock()
        keyStampGate.schedule(wait) { [weak self] in
            self?.keyStampLapseCheck()
        }
    }
}
