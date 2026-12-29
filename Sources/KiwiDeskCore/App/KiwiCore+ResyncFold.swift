import Foundation

/// Which re-sync a fold stands for (#4017, V1-13).
enum ResyncKind {
    /// A Desktop switch's bulk re-sync: its pass snaps.
    case desktopResync
    /// One app's reconcile (⌘H, unhide, a launch's listed
    /// windows) or its quit (#4433): its pass moves as the act it
    /// answers.
    case reconcile
}

/// What a re-sync owes once it ends: one pass for the event
/// retiles it folded, then the work that must follow that pass,
/// in the order it was owed.
struct ResyncFold {
    let kind: ResyncKind
    var owesRetile = false
    /// The earliest press a folded event answers (#2187).
    var pressedAt: Date?
    /// The newest window a folded event created, as
    /// `MotionGate.Owed.merged` keeps it.
    var newlyCreatedWindow: WindowID?
    /// The focus its closes lost, handed on once (#4433).
    var closeReturns = CloseReturnDebts()
    var afterPass: [@MainActor () -> Void] = []

    init(kind: ResyncKind) { self.kind = kind }

    /// Notes one folded event's arrival and press: the newest
    /// arrival, the earliest press.
    mutating func note(arrival: WindowID?, press: Date?) {
        newlyCreatedWindow = arrival ?? newlyCreatedWindow
        if let press { pressedAt = min(pressedAt ?? press, press) }
    }
}

/// A bulk re-sync as ONE pass: the generic structural retile in
/// `handle(_:)` is owed rather than run for each window the
/// re-sync adds or removes. A retile an arm runs itself (a float
/// flip, a follow) is not folded. An inner fold joins the outer,
/// whatever its kind.
extension KiwiCore {
    /// Runs `body`, then one pass if any event retile was owed,
    /// then the close-return and the owed after-pass work, the
    /// z-order arms, which go after the pass that places the
    /// row (#153). A switch's pass is the switch's own, so the
    /// motion gate never holds it (#804) and it snaps like
    /// `handleDesktopChange`'s. A reconcile's pass is an event
    /// pass, under the press its events answer.
    func foldingResync(_ kind: ResyncKind, _ body: () -> Void) {
        guard resyncFold == nil else { return body() }
        resyncFold = ResyncFold(kind: kind)
        body()
        let batch = resyncFold ?? ResyncFold(kind: kind)
        resyncFold = nil
        if batch.owesRetile { runFoldedPass(batch) }
        payCloseReturns(batch.closeReturns)
        for work in batch.afterPass { work() }
    }

    private func runFoldedPass(_ batch: ResyncFold) {
        switch batch.kind {
        case .desktopResync:
            tiler.motionGate.exemptingSwitch {
                retile(animated: false, pass: .event)
            }
        case .reconcile:
            withAppActPress(batch.pressedAt) {
                retile(newlyCreatedWindow: batch.newlyCreatedWindow)
            }
        }
    }

    /// `handle`'s structural retile: owed to the running re-sync's
    /// one pass, else run now, under the user's own close or open
    /// (#2187).
    func eventRetile(
        _ event: KiwiEvent,
        effects: AppliedEffects,
        reason: WindowGoneReason?,
        newlyCreatedWindow: WindowID?
    ) {
        if !foldIntoResync(
            event,
            effects: effects,
            reason: reason,
            newlyCreatedWindow: newlyCreatedWindow
        ) {
            withAppActMotion(event, effects: effects, reason: reason) {
                retile(newlyCreatedWindow: newlyCreatedWindow)
            }
        }
    }

    /// Folds `event`'s retile into the running re-sync, if one
    /// runs; false asks the caller to retile now.
    private func foldIntoResync(
        _ event: KiwiEvent,
        effects: AppliedEffects,
        reason: WindowGoneReason?,
        newlyCreatedWindow: WindowID?
    ) -> Bool {
        guard var fold = resyncFold else { return false }
        fold.owesRetile = true
        if fold.kind == .reconcile {
            fold.note(
                arrival: newlyCreatedWindow,
                press: appActPress(event, effects: effects, reason: reason)
            )
        }
        resyncFold = fold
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
