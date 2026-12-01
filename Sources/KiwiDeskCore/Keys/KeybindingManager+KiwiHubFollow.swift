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
            !layerBindsFollowChord()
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
        guard old.takesFollowChord != modifierTapHold.takesFollowChord,
            !isSuspended, !keyboardTapRefused
        else { return }
        // A tap refused now re-arms through `activate`, whose Carbon
        // fallback the side rows need.
        let layer = currentLayer
        if !armKeyboardTap(arming(orderedRows(layer), layer: layer)) {
            activate(layer)
        }
    }

    /// Whether the current layer answers ⌃↩ on both sides, as a row
    /// or a leader: a sided one does so only while sides are off,
    /// when Carbon reads it either-side; on, it wins its side alone.
    private func layerBindsFollowChord() -> Bool {
        let combos =
            Array(bindings(for: currentLayer).keys)
            + sequences(for: currentLayer).map(\.leader)
        return combos.contains {
            $0.keyCode == UInt32(kVK_Return)
                && $0.modifiers.unsided == .control
                && (!modifierSides || !$0.modifiers.isSided)
        }
    }
}
