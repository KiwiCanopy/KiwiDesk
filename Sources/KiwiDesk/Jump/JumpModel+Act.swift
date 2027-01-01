import Foundation
import KiwiDeskCore

/// ⌘Q, ⌘H, ⌘W and ⌘M on the selection (#3951); what they share with
/// the Space overview is `JumpActHost`'s.
extension JumpModel: JumpActHost {
    /// What the keys act on now, with its app's name: the selected
    /// row, the strip's app on a tile with no row, or the window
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

    func act(_ act: JumpAct) {
        if scope == .spaces { endDesktopsRefusal() }
        guard let (target, app) = actTarget else { return onDeadKey() }
        run(act, on: target, app: app)
    }

    func actGone() { pickGone() }

    /// Says why, on the row where it still has one.
    func refuseAct(
        _ block: JumpActBlock,
        on target: JumpActTarget,
        app: String
    ) {
        let spoken = JumpActText.refusedSpoken(app, block)
        if scope == .spaces {
            guard let id = target.window else { return }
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
            case .window(let match):
                JumpActTarget(match.entry).isSame(as: target)
            case .app(let app): .app(app.app.bundleID) == target
            case .more: false
            }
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
        guard let (snapshot, candidates) = loadList() else { return }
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

    /// What the footer says of the four keys; nil where the side
    /// has no window they could act on.
    var footerActs: JumpFooterActs? {
        guard scope == .windows || (scope == .spaces && actTarget != nil)
        else { return nil }
        return JumpFooterActs(
            live: Set(JumpAct.allCases.filter(acts(_:))),
            reversed: actTarget?.target.reversed ?? []
        )
    }
}
