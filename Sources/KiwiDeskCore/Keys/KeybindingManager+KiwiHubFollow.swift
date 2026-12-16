import Carbon.HIToolbox
import Foundation

extension KeyboardTap {
    /// The id the tap fires for the Desktop overview's ⌃↩ (#3761).
    /// Inside the leaders' range by value: safe only because a side
    /// row fires through `fire`, never `fireOrOpen`.
    static let kiwiHubFollowID: UInt32 = .max - 1
}

/// The Desktop overview's ⌃↩, which macOS answers as "Show
/// contextual menu" before the panel sees it (#3761).
extension KeybindingManager {
    /// The follow row the side tap answers under the overview's
    /// hold; none otherwise, while suspended, or where the layer
    /// binds ⌃↩ itself, since a shortcut on a KiwiHub key wins.
    func followRows() -> [SideTapRow] {
        guard modifierTapHold.takesFollowChord, !isSuspended,
            !layerBinds(
                KeyCombo(keyCode: UInt32(kVK_Return), modifiers: .control)
            )
        else { return [] }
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
        if old.takesFollowChord != modifierTapHold.takesFollowChord {
            rearmKeyboardTap()
        }
    }
}
