import AppKit
import KiwiDeskCore

/// What the footer and a pick read of the panel's state: the
/// modifiers that count now, and whether anything is selected.
extension JumpModel {
    /// The opener's modifiers, none of which a pick reads: those
    /// still held from it, and all of the shortcut's while letting go
    /// picks, since a quick let-go leaves none to latch (#3964).
    private var openerModifiers: NSEvent.ModifierFlags {
        staleModifiers.union(release?.keys ?? [])
    }

    /// `flags` as a pick reads them: the stale ones left out.
    func pickModifiers(_ flags: NSEvent.ModifierFlags)
        -> NSEvent.ModifierFlags
    {
        flags.subtracting(openerModifiers)
    }

    /// ⇧⌥⌘⌃ as a pick reads them, the stale ones left out: the
    /// footer's pick hints light from them (#3168, #3677).
    var heldModifiers: NSEvent.ModifierFlags {
        pressedModifiers.subtracting(openerModifiers)
    }

    /// Writes what a pick reads of the keys held now, owed after any
    /// change to them or to the opener's.
    func readPickModifiers() {
        let flags = heldModifiers
        if flags != input.pickModifiers { input.pickModifiers = flags }
        let command = flags.contains(.command)
        let shift = flags.contains(.shift)
        let option = flags.contains(.option)
        if command != commandHeld { input.commandHeld = command }
        if shift != shiftHeld { input.shiftHeld = shift }
        if option != optionHeld { input.optionHeld = option }
    }

    /// Whether the field names a profile rather than filtering.
    var isNaming: Bool { scope == .view && naming != nil }

    /// Whether the selection is an Applications row: the footer's ↩
    /// opens and Move here and Swap here light for none (#3704).
    var selectionOpens: Bool { list.selectedApp != nil }

    /// Whether ⌘↩ has an app: a selected row, or the strip's tile
    /// (#3704).
    var opensNewWindow: Bool {
        guard scope == .windows, !list.isOnMore else { return false }
        if let entry = list.selected?.entry {
            return JumpAppText.opensNewWindow(entry.pid)
        }
        return list.selection != nil || list.stripApp != nil
    }

    /// Whether a row's label names ⌘↩ now: the held keys press it,
    /// read off the chord table, and the row's app can open one
    /// (#3769).
    func namesNewWindow(_ pid: pid_t?) -> Bool {
        JumpPick.of(heldModifiers) == .newWindow
            && JumpAppText.opensNewWindow(pid)
    }

    /// Whether the side shown has a selection a pick acts on.
    var hasSelection: Bool {
        switch scope {
        case .windows: return list.selection != nil
        case .shortcuts: return false
        case .view: return view?.selected?.isApplicable == true
        case .clipboard: return clipboard?.list?.selectedID != nil
        case .spaces:
            return desktops.map {
                $0.state.place != nil || $0.state.strip != nil
            } ?? false
        }
    }
}
