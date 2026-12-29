import AppKit
import KiwiDeskCore

extension JumpKey {
    /// The Desktops side's own keys (#1229): ← → move as on View,
    /// ⌘↓ ⌘↑ open and leave a Space, and ↩ reads its modifier —
    /// ⇧ a window moves and you stay, ⌥ Swap here, ⌃ and follow,
    /// ⌃⌘ and show its lineup, ⌘ pick up. ⌃⌘1–9 choose that lineup
    /// (#4472). ⌘← ⌘→ step the lineups while `lineups` says one can
    /// show, else they stay the field's (#4229).
    static func desktops(
        _ keyCode: UInt16,
        _ held: NSEvent.ModifierFlags,
        lineups: Bool
    ) -> JumpKey? {
        switch keyCode {
        case left, right:
            if held == .command, lineups {
                return .stepLineup(keyCode == left ? -1 : 1)
            }
            guard held.subtracting(.shift).isEmpty else { return nil }
            return .side(keyCode == left ? -1 : 1)
        case up, down:
            guard held == .command else { return nil }
            return keyCode == down ? .openSpace : .leaveSpace
        case returnKey, enter:
            switch held {
            case []: return .pick(moveHere: false)
            case .shift: return .pick(moveHere: true)
            case .option, [.option, .shift]: return .swapHere
            case .control: return .follow
            case [.control, .command]: return .followLineup
            case .command: return .pickUp
            default: return .dead
            }
        case sKey:
            return held == .command ? .keep : nil
        default:
            guard held == [.control, .command] else { return nil }
            return digit(keyCode).map { .quickLineup($0) }
        }
    }
}
