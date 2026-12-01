import Carbon.HIToolbox
import Foundation

extension KeyboardTap {
    /// The id the tap fires for the Desktop overview's ⌃↩ (#3761),
    /// beside `sequenceFireID`, far past the leaders' range.
    static let kiwiHubFollowID: UInt32 = .max - 1
}

/// The Desktop overview's ⌃↩ (#3761). macOS ships "Show contextual
/// menu" on ⌃↩ (symbolic hotkey 159) and answers it before the
/// panel sees the press, so while the overview is key the side tap
/// takes the chord and hands it to the panel. No macOS setting is
/// written; the tap holds the chord only while `ModifierTapHold`
/// says the overview is key.
extension KeybindingManager {
    /// The follow row the side tap answers under the overview's
    /// hold; none otherwise, or while suspended.
    func followRows() -> [SideTapRow] {
        guard modifierTapHold.takesFollowChord, !isSuspended else {
            return []
        }
        return [
            SideTapRow(
                keyCode: UInt32(kVK_Return),
                modifiers: .control,
                id: KeyboardTap.kiwiHubFollowID
            )
        ]
    }

    /// The hold's one reaction: the tap holds the new taps, and
    /// takes or drops ⌃↩ when the overview gains or loses the keys.
    func holdChanged(from old: ModifierTapHold) {
        keyboardTap?.holdTaps(modifierTapHold)
        guard old.takesFollowChord != modifierTapHold.takesFollowChord,
            !isSuspended
        else { return }
        // A refused tap re-arms through `activate`, whose Carbon
        // fallback the side rows need.
        let layer = currentLayer
        if !armKeyboardTap(arming(orderedRows(layer), layer: layer)) {
            activate(layer)
        }
    }
}
