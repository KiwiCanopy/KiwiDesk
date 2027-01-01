import KiwiDeskCore

/// ⌘Q, ⌘H, ⌘W and ⌘M on the selected window (#4528); what they share
/// with KiwiHub is `JumpActHost`'s.
extension SpaceOverviewModel: JumpActHost {
    var leaving: Bool { isOver }

    /// Nothing while windows are picked up or none is selected.
    var actTarget: (target: JumpActTarget, app: String)? {
        guard !carry.isActive, lift == nil,
            query.isEmpty || !matches.isEmpty,
            let id = selection?.window,
            let window = selectedSpace?.window(id)?.info
        else { return nil }
        return (.window(id, pid: window.pid), window.app)
    }

    func act(_ act: JumpAct) {
        guard let (target, app) = actTarget else { return onDeadKey() }
        run(act, on: target, app: app)
    }

    /// The line says it: a window here has no row of its own.
    func refuseAct(
        _ block: JumpActBlock,
        on target: JumpActTarget,
        app: String
    ) {
        say(JumpActText.refusedSpoken(app, block))
    }

    func actGone() {
        reload()
        onDeadKey()
    }

    /// Whether the line says something in place of the keys.
    var isSaying: Bool { refusal != nil || acts.notice != nil }

    func clearLine() {
        refusal = nil
        endActNotice()
    }

    func reread() { reload() }

    /// A press on the selected window that has not landed yet.
    var stuckAct: JumpActs.Press? {
        actTarget.flatMap { acts.stuck(on: $0.target) }
    }
}
