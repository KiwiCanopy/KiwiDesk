import AppKit
import Observation

/// KiwiHub's per-event input: the modifiers held and the item the
/// pointer lifts (#4016 ▸ Ruling). Observed per property, so a change
/// redraws only the bodies that read it; `JumpPanelView`'s body reads
/// none (`JumpPanelInputTrackingTests`).
@MainActor
@Observable
final class JumpInput {
    /// ⌘ pressed afresh: the side switch's chords. The rows' numbers
    /// ask `number(on:)`, which counts the opener's ⌘ too (#4353).
    var commandHeld = false
    var shiftHeld = false
    /// ⌥ previews Swap here (#2885).
    var optionHeld = false
    /// ⇧⌥⌘⌃ as a pick reads them (`JumpModel.pickModifiers`), for the
    /// ⌘ numbers (#4274).
    var pickModifiers: NSEvent.ModifierFlags = []
    /// ⇧⌥⌘⌃ held now, stale or not, for Tab's and the opener's hints.
    var pressedModifiers: NSEvent.ModifierFlags = []
    /// Modifiers still held from the chord that opened or stepped
    /// the panel: none counts for a pick until it is let go (#3168).
    var staleModifiers: NSEvent.ModifierFlags = []
    /// The item the pointer lifts, grey; never the selection
    /// (#2365).
    var hover: JumpHover?
}
