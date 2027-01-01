import KiwiDeskCore

/// A panel whose selection ⌘Q, ⌘H, ⌘W and ⌘M act on while it stays
/// open: KiwiHub (#3951) and the Space overview (#4528). Core is asked
/// at the press, as for every pick (#2885).
@MainActor
protocol JumpActHost: AnyObject {
    var acts: JumpActs { get set }
    var actDoors: JumpActDoors { get }
    /// What the keys act on now, with its app's name.
    var actTarget: (target: JumpActTarget, app: String)? { get }
    /// Closing: an answer that comes now says nothing.
    var leaving: Bool { get }
    var onAnnounce: (String) -> Void { get }
    /// Says why, where the panel shows `target`.
    func refuseAct(
        _ block: JumpActBlock,
        on target: JumpActTarget,
        app: String
    )
    /// The press found its window gone or changed: reads the desk
    /// again and does nothing else.
    func actGone()
    /// Reads the desk again.
    func reread()
}

extension JumpActHost {
    /// Whether `act` would do something now: what lights its hint.
    func acts(_ act: JumpAct) -> Bool {
        actTarget.map { actDoors.refusal(act, $0.target) == nil } ?? false
    }

    func run(_ act: JumpAct, on target: JumpActTarget, app: String) {
        guard actDoors.stands(act, target) else { return actGone() }
        if let block = actDoors.refusal(act, target) {
            return refuseAct(block, on: target, app: app)
        }
        acts.ask(
            JumpActs.Press(
                act: act,
                target: target,
                app: app,
                deadline: JumpActs.uptime() + JumpActs.patience
            )
        )
        actDoors.run(act, target) { [weak self] block in
            guard let self, !leaving else { return }
            acts.drop(act, target)
            refuseAct(block, on: target, app: app)
        }
    }

    /// Files the presses by what has landed, and says what is still
    /// there where the selection is still on it.
    func settleActs() {
        guard !leaving else { return }
        let (late, landed) = acts.settle(at: JumpActs.uptime()) {
            actDoors.landed($0.act, $0.target)
        }
        if landed || !late.isEmpty { reread() }
        guard let press = late.last else { return }
        onAnnounce(JumpActText.staysSpoken(press))
        if let now = actTarget?.target, acts.stuck(on: now) == press {
            acts.notice = press
        }
    }

    func endActNotice() {
        if acts.notice != nil { acts.notice = nil }
        if acts.refusal != nil { acts.refusal = nil }
    }
}
