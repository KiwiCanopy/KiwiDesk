import Foundation

/// What a Desktop switch's re-sync owes once it ends: one pass
/// for the event retiles it folded, then the work that must follow
/// that pass, in the order it was owed.
struct ResyncFold {
    var owesRetile = false
    var afterPass: [@MainActor () -> Void] = []
}

/// The Desktop switch's bulk re-sync as ONE pass: the generic
/// structural retile in `handle(_:)` is owed rather than run for
/// each window the re-sync adds or removes. A retile an arm runs
/// itself (a float flip, a follow) is not folded.
extension KiwiCore {
    /// Runs `body`, then one switch pass if any event retile was
    /// owed, then the owed after-pass work — the close-return
    /// raise and the z-order arms, which go after the pass that
    /// places the row (#153). The pass is the switch's own, so
    /// the motion gate never holds it (#804) and it snaps like
    /// `handleDesktopChange`'s.
    func foldingResync(_ body: () -> Void) {
        guard resyncFold == nil else { return body() }
        resyncFold = ResyncFold()
        body()
        let batch = resyncFold ?? ResyncFold()
        resyncFold = nil
        if batch.owesRetile {
            tiler.motionGate.exemptingSwitch {
                retile(animated: false, pass: .event)
            }
        }
        for work in batch.afterPass { work() }
    }

    /// Folds an event retile into the running re-sync, if one
    /// runs; false asks the caller to retile now.
    func foldIntoResync() -> Bool {
        guard resyncFold != nil else { return false }
        resyncFold?.owesRetile = true
        return true
    }

    /// Runs `work` now, or after the running re-sync's pass.
    func afterResync(_ work: @escaping @MainActor () -> Void) {
        if resyncFold != nil {
            resyncFold?.afterPass.append(work)
        } else {
            work()
        }
    }
}
