import KiwiDeskCore
import SwiftUI

/// What a conflict COSTS the row (#1126) — the reading every row
/// surface narrates and draws from. Core names the collision
/// (`Conflict`, #96); whether macOS currently answers the chord is
/// machine state the GUI reads (#1105), so the severity is derived
/// here, at the boundary, never in `KeybindingConflicts`.
///
/// The precedence is measured, not folklore (#1126, 2026-09-03):
/// an ENABLED symbolic hotkey is answered by macOS before the
/// binding hears the press, so that row never fires; a layer is
/// one `[KeyCombo: ref]` table, so of two rows on one chord
/// exactly one fires; a chord every app's menus carry (⌘W) is
/// WON by KiwiDesk, so the app loses it. ⌘Tab and ⌥⌘Esc, outside
/// the symbolic table, are macOS's too (#1275, 2026-10-10), and no
/// setting switches them off. A row the keyboard tap decides — a
/// leader, a step key, a sided row, any row on ⌘⇥, ⇧⌘⇥ or ⌘Space
/// (#3136) — wins them, save ⌥⌘Esc; `⌃⌥space` is KiwiDesk's on
/// either path, and a Carbon row on `⌃space` fires while macOS
/// still switches the input source (#3239, #3311, #3331, #3504;
/// `SystemShortcut.answer(on:)`).
enum ConflictSeverity: Equatable {
    /// A chord macOS answers first on the row's press path
    /// (`SystemShortcut.answer(on:)`) while it has the shortcut on:
    /// the row never fires.
    case dead(SystemShortcut)
    /// macOS holds the chord but has it switched off (the Zoom
    /// and Invert Colors families): the row works until the
    /// user turns that feature on.
    case dormant(SystemShortcut)
    /// A chord every app's menus carry: the row works and every
    /// app loses that item's shortcut while it is bound.
    case shadowsApps(SystemShortcut)
    /// A sequence's step key on a chord macOS answers: the key wins
    /// it while the sequence is open, macOS loses it then (#3173).
    case takesFromMacOS(SystemShortcut)
    /// A macOS shortcut KiwiDesk wins on the row's path (#3239,
    /// #3311): the row works and macOS loses the chord while it is
    /// bound.
    case winsFromMacOS(SystemShortcut)
    /// A macOS shortcut that still answers beside the row (#3504):
    /// the press fires both while macOS has it on; with it off only
    /// the row fires, until it is turned back on.
    case firesWithMacOS(SystemShortcut, macOSOn: Bool)
    /// Another row of the same layer holds the chord: one of the
    /// two fires, the other is silent.
    case duplicate(KeyBinding)
    /// Another row differs only in a modifier's side, and sides are
    /// not told apart (#2601 ▸ Ruling 5): one of the two fires, and
    /// the switch separates them.
    case sideCollapse(KeyBinding)
    /// Rows naming each side of this either-side row take every
    /// key from it (#3256): it never fires.
    case sidesTaken([KeyBinding])
    /// The chord string does not parse.
    case unrecognized

    /// The other row holding the chord, for a duplicate or a side
    /// collapse.
    var otherBinding: KeyBinding? {
        switch self {
        case .duplicate(let other), .sideCollapse(let other):
            return other
        case .sidesTaken(let takers):
            return takers.first
        default: return nil
        }
    }

    /// The reading of `conflict` on a machine whose switched-off
    /// system shortcuts are `disabled`
    /// (`SettingsModel.disabledSystemShortcuts()`). With
    /// `tapRefused` a row the tap would answer is Carbon's, as the
    /// manager's fallback registers it.
    static func of(
        _ conflict: Conflict,
        disabled: Set<SystemShortcut>,
        tapRefused: Bool
    ) -> ConflictSeverity {
        switch conflict.target {
        case .systemShortcut(let shortcut, let path):
            if shortcut.isUniversalAccelerator {
                return .shadowsApps(shortcut)
            }
            let off = disabled.contains(shortcut)
            // A leader has no Carbon fallback (#1871), so macOS's
            // shortcut alone answers.
            if tapRefused, !off, conflict.binding.isSequence {
                return .dead(shortcut)
            }
            switch shortcut.answer(on: tapRefused ? .carbon : path) {
            case .kiwiDesk: return .winsFromMacOS(shortcut)
            case .both: return .firesWithMacOS(shortcut, macOSOn: !off)
            case .macOS: return off ? .dormant(shortcut) : .dead(shortcut)
            }
        case .otherBinding(let who):
            return .duplicate(who)
        case .sideCollapse(let who):
            return .sideCollapse(who)
        case .sidesTaken(let takers):
            return .sidesTaken(takers)
        case .unrecognized:
            return .unrecognized
        }
    }

    /// The reading of a step key on a chord macOS answers while its
    /// sequence is open (`KiwiCore.sequenceStepShortcut`), by the rule
    /// a row takes: the keyboard tap decides a step key (#3311). Core
    /// hands no app menu chord and no switched-off one, so neither
    /// `.shadowsApps` nor `.dormant` is asked here.
    static func ofStep(on shortcut: SystemShortcut) -> ConflictSeverity {
        switch shortcut.answer(on: .keyboardTap) {
        case .kiwiDesk: return .takesFromMacOS(shortcut)
        case .both: return .firesWithMacOS(shortcut, macOSOn: true)
        case .macOS: return .dead(shortcut)
        }
    }

    /// Whether macOS has the shortcut off, so the row works alone
    /// until it is turned back on: an info line, nothing to fix.
    var macOSHasItOff: Bool {
        switch self {
        case .dormant, .firesWithMacOS(_, macOSOn: false): return true
        default: return false
        }
    }

    /// Whether the row cannot fire as things stand — the reading
    /// the loud row treatment keys on. A duplicate is not dead:
    /// one of its two rows works, and which one is the user's to
    /// settle by clearing the other.
    var isDead: Bool {
        switch self {
        case .dead, .sidesTaken: return true
        default: return false
        }
    }
}
