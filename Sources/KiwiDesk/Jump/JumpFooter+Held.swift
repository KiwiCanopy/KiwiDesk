import AppKit
import KiwiDeskCore

/// The two readings of the held keys a footer hint takes (#3677):
/// a pick hint the latched set its key reads, Tab and the opener
/// the keys held now. A line fits on every pair of them.
extension JumpFooter {
    /// The keys Tab, the opener and its back chord read.
    var now: NSEvent.ModifierFlags { heldNow ?? modifiers }

    /// One state a line fits on: what a pick reads, and the keys
    /// held now, raw.
    struct Held: Hashable {
        let latched: UInt
        let now: UInt
    }

    /// Every state the panel draws: ⇧⌥⌘ held now, with or without
    /// ⌃, and each part of them still latched from the opener.
    static let fittingStates: [Held] = heldStates.flatMap { held in
        [held, held.union(.control)].flatMap { now in
            heldStates.filter { held.isSuperset(of: $0) }.map {
                Held(latched: $0.rawValue, now: now.rawValue)
            }
        }
    }

    /// This footer in `state`.
    func holding(_ state: Held) -> JumpFooter {
        var footer = self
        footer.modifiers = NSEvent.ModifierFlags(rawValue: state.latched)
        footer.heldNow = NSEvent.ModifierFlags(rawValue: state.now)
        return footer
    }

    /// The first `shown` hints in each state, each distinct line
    /// once.
    func fittingLines(_ shown: Int) -> [[String]] {
        var lines: [[String]] = []
        for state in Self.fittingStates {
            let line = Array(holding(state).hints.prefix(shown))
            if !lines.contains(line) { lines.append(line) }
        }
        return lines
    }

    /// One state per distinct Windows line at `level`.
    func fittingWindows(_ level: Int) -> [Held] {
        var seen: [[String]] = []
        return Self.fittingStates.filter { state in
            let held = NSEvent.ModifierFlags(rawValue: state.latched)
            let line = holding(state).windowsDrawn(held: held, level: level)
            if seen.contains(line) { return false }
            seen.append(line)
            return true
        }
    }
}
