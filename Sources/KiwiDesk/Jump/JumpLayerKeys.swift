import AppKit
import KiwiDeskCore

/// Which keys the current layer's shortcuts take from the panel: they
/// run ahead of it (#3761), so a hint or a ⌘ number asks here before
/// it promises a press (#4267, #4269). The caller hands the held keys
/// in, so only the body that draws them reads the input (#4016).
struct JumpLayerKeys: Equatable {
    /// `KeybindingManager.layerChords`: a shortcut told apart by its
    /// side takes one side's press alone and is not among them.
    var chords: Set<KeyCombo> = []
    /// Hyper is down, so its rows answer the bare key.
    var hyperHeld = false

    func take(_ key: UInt16, under held: NSEvent.ModifierFlags) -> Bool {
        let press = KeyCombo(keyCode: key, flags: held)
        if chords.contains(press) { return true }
        return hyperHeld
            && chords.contains(
                KeyCombo(
                    keyCode: press.keyCode,
                    modifiers: press.modifiers.union(.hyper)
                )
            )
    }

    /// The ⌘ number to show: nil where a shortcut takes its digit,
    /// each number on its own (#4269).
    func shown(_ number: Int?, under held: NSEvent.ModifierFlags) -> Int? {
        guard let number, JumpKey.digitRows.indices.contains(number - 1)
        else { return nil }
        let digit = UInt16(JumpKey.digitRows[number - 1])
        return take(digit, under: held) ? nil : number
    }
}

extension JumpModel {
    /// The one reading the footer's hints and the ⌘ numbers share.
    var layerKeys: JumpLayerKeys {
        JumpLayerKeys(chords: layerChords, hyperHeld: hold.hyperHeld)
    }
}
