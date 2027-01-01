import AppKit
import KiwiDeskCore

/// KiwiHub's key dispatch (#1875, #2229): a side switch, naming,
/// each side's own keys, and the Windows side's list keys.
extension JumpModel {
    /// `repeated` is a key held down: a step then stops at an end
    /// rather than wrapping past it (#2897), and a key that does not
    /// repeat does nothing (#4343).
    func handle(_ key: JumpKey, repeated: Bool) {
        guard !leaving, !repeated || key.repeats else { return }
        touched = true
        restPointer()
        endActNotice()
        if key.keepsOpen { stayOpen() }
        if case .act(let act) = key {
            self.act(act)
            return
        }
        if case .stepScope(let forward) = key {
            setScope(scope.stepped(forward: forward, in: sides))
            return
        }
        if isNaming {
            handleNaming(key)
            return
        }
        switch scope {
        case .windows: break
        case .shortcuts:
            handleShortcuts(key)
            return
        case .view:
            handleView(key, repeated: repeated)
            return
        case .spaces:
            handleDesktops(key, repeated: repeated)
            return
        case .clipboard:
            handleClipboard(key, repeated: repeated)
            return
        }
        switch key {
        case .step(let delta):
            release?.chose = true
            move(by: delta, wrap: !repeated)
        case .page(let direction):
            release?.chose = true
            move(by: direction * rowCap)
        case .pick(let moveHere):
            if let index = list.selection {
                pick(index, moveHere ? .moveHere : .jump)
            }
        case .swapHere:
            if let index = list.selection { pick(index, .swapHere) }
        case .quick(let index, let moveHere):
            if let row = list.row(ofDigit: index) {
                pick(row, moveHere ? .moveHere : .jump)
            }
        case .quickSwap(let index):
            if let row = list.row(ofDigit: index) { pick(row, .swapHere) }
        case .escape:
            if list.query.isEmpty {
                onClose()
            } else {
                query = ""
            }
        case .dead:
            onDeadKey()
        case .side(let delta):
            stepTile(delta, wrap: !repeated)
        case .newWindow:
            pickNewWindow()
        case .stepScope, .keep, .settings, .swallow, .openSpace,
            .leaveSpace, .pickUp, .follow, .followLineup, .quickLineup, .act,
            .stepLineup, .clipboard:
            break
        }
    }
}
