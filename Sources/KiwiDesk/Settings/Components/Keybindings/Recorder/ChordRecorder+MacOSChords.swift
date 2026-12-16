import AppKit
import KiwiDeskCore

extension ChordRecorder {
    /// Asks for the chords macOS would answer before this app's
    /// monitor hears them (⌘⇥, ⇧⌘⇥, ⌘Space: #3136); nil lets go.
    typealias TakeMacOSChords =
        @MainActor ((@MainActor (KeyCombo) -> Void)?) -> Void

    /// One of them was pressed: recorded as any key press is, with
    /// the sides that were down.
    func heard(_ chord: KeyCombo) {
        handle(
            .keyDown,
            keyCode: UInt16(chord.keyCode),
            flags: NSEvent.ModifierFlags(
                rawValue: UInt(chord.modifiers.eventFlags.rawValue)
            )
        )
    }
}
