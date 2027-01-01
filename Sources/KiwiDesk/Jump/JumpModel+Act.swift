import Foundation
import KiwiDeskCore

/// ⌘Q, ⌘H and ⌘W on the selection (#3951): Core is asked at the
/// press, as for every pick (#2885), and KiwiHub stays open.
extension JumpModel {
    /// What the keys act on now, with its app's name: the selected
    /// row, the strip's app on a tile with none selected, or the window
    /// selected inside a Space on the Spaces side — nothing while carrying.
    var actTarget: (target: JumpActTarget, app: String)? {
        switch scope {
        case .windows:
            // The line names no app, the strip's least of all.
            if list.isOnMore { return nil }
            if let entry = list.selected?.entry {
                return (JumpActTarget(entry), entry.app)
            }
            if let app = list.selectedApp?.app {
                return (.app(app.bundleID), app.name)
            }
            return list.stripApp.map { (.process($0.pid), $0.name) }
        case .spaces:
            guard let state = desktops?.state, !state.isCarrying,
                let window = state.window.flatMap(state.overview.window)
            else { return nil }
            return (.window(window.id, pid: window.pid), window.app)
        case .shortcuts, .view, .clipboard:
            return nil
        }
    }

    /// Whether `act` would do something now: what lights its hint.
    func acts(_ act: JumpAct) -> Bool {
        actTarget.map { actDoors.refusal(act, $0.target) == nil } ?? false
    }

    func act(_ act: JumpAct) {
        if scope == .spaces { endDesktopsRefusal() }
        guard let (target, app) = actTarget else { return onDeadKey() }
        if act == .close, scope == .windows,
            let row = list.selected?.entry.target, !holds(row)
        {
            return pickGone()
        }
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
        actDoors.run(act, target) { [weak self] in
            guard let self, !leaving else { return }
            acts.drop(act, target)
            refuseAct(.noCloseButton, on: target, app: app)
        }
    }

    /// Says why, on the row where it still has one.
    private func refuseAct(
        _ block: JumpActBlock,
        on target: JumpActTarget,
        app: String
    ) {
        let spoken = JumpActText.refusedSpoken(app, block)
        if scope == .spaces {
            guard case .window(let id, _) = target else { return }
            return refuseDesktops(
                JumpActText.refused(block),
                swelling: .window(id)
            )
        }
        appRefusal = nil
        acts.refusal = block
        guard let row = row(of: target) else { return noteRefusal(spoken) }
        refuse(row, spoken: spoken)
    }

    private func row(of target: JumpActTarget) -> Int? {
        list.rows.firstIndex {
            switch $0 {
            case .window(let match): JumpActTarget(match.entry) == target
            case .app(let app): .app(app.app.bundleID) == target
            case .more: false
            }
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

    /// Reads the desk again: the Windows list whatever side is up,
    /// since ⇥ back to it draws what it holds, and the open Spaces
    /// side, once a carry has ended. The selection moves only where
    /// its own row is gone.
    func reread() {
        rereadList()
        refreshDesktops()
    }

    private func rereadList() {
        guard let (snapshot, candidates) = actDoors.loadList() else {
            return
        }
        let pids = Set(
            (snapshot.entries + [snapshot.yours].compactMap { $0 })
                .map(\.pid)
        ).subtracting(icons.keys)
        if !pids.isEmpty { icons.merge(loadIcons(pids)) { $1 } }
        let before = list.selectedID
        // Both name a row by its place.
        refusedRow = nil
        revealedRow = nil
        moveStrip { $0.refresh(snapshot, candidates: candidates) }
        guard scope == .windows, list.selectedID != before
        else { return }
        onAnnounce(selectionSpoken)
    }

    var selectionSpoken: String {
        if let match = list.selected { return JumpRowText.spoken(match.entry) }
        if let app = list.selectedApp { return JumpAppText.spoken(app.app) }
        if list.isOnMore {
            return JumpMoreText.spoken(list.moreCount, open: list.isMoreOpen)
        }
        return emptyText
    }

    /// What the footer says of the three keys; nil where the side
    /// has no window they could act on.
    var footerActs: JumpFooterActs? {
        guard scope == .windows || (scope == .spaces && actTarget != nil)
        else { return nil }
        return JumpFooterActs(
            live: Set(JumpAct.allCases.filter(acts(_:))),
            shows: actTarget?.target.isHiddenApp ?? false
        )
    }

    func endActNotice() {
        if acts.notice != nil { acts.notice = nil }
        if acts.refusal != nil { acts.refusal = nil }
    }
}
