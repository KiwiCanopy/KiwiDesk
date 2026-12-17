import AppKit
import KiwiDeskCore

/// What the footer and a pick read of the panel's state: the
/// modifiers that count now, and whether anything is selected.
extension JumpModel {
    /// `flags` as a pick reads them: the stale ones left out.
    func pickModifiers(_ flags: NSEvent.ModifierFlags)
        -> NSEvent.ModifierFlags
    {
        flags.subtracting(staleModifiers)
    }

    /// ⇧⌥⌘⌃ as a pick reads them, the stale ones left out: the
    /// footer's pick hints light from them (#3168, #3677).
    var heldModifiers: NSEvent.ModifierFlags {
        pressedModifiers.subtracting(staleModifiers)
    }

    /// Whether the field names a profile rather than filtering.
    var isNaming: Bool { scope == .view && naming != nil }

    /// Whether the selection is an Applications row: the footer's ↩
    /// opens and Move here and Swap here light for none (#3704).
    var selectionOpens: Bool { list.selectedApp != nil }

    /// Whether ⌘↩ has an app: a selected row, or the strip's tile
    /// (#3704).
    var opensNewWindow: Bool {
        guard scope == .windows else { return false }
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
        case .desktops: return desktops?.place != nil
        }
    }
}
