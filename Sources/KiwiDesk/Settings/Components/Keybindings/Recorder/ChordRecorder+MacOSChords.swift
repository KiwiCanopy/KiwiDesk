import AppKit
import KiwiDeskCore

extension ChordRecorder {
    /// Asks for the chords macOS would answer before this app's
    /// monitor hears them (⌘⇥, ⇧⌘⇥, ⌘Space: #3136); nil lets go.
    typealias TakeMacOSChords =
        @MainActor ((@MainActor (KeyCombo) -> Void)?) -> Void

    /// One of them was pressed. It is recorded once ⌘ is let go:
    /// recording lets the chords go, and a held key's next repeat
    /// would reach macOS.
    func heard(_ chord: KeyCombo) {
        guard commandHeld() else { return record(chord) }
        waitingChord = chord
        onPreview(
            ChordGlyphs.render(
                sides == nil ? chord.unsided : chord,
                layoutChar: LayoutKeyGlyph.char
            )
        )
    }

    /// ⌘'s release while a chord waits for it; false for any other
    /// change.
    func recordsWaitingChord(_ flags: NSEvent.ModifierFlags) -> Bool {
        guard let chord = waitingChord else { return false }
        if !flags.contains(.command) { record(chord) }
        return true
    }

    /// Recorded as any key press is, with the sides that were down.
    private func record(_ chord: KeyCombo) {
        handle(
            .keyDown,
            keyCode: UInt16(chord.keyCode),
            flags: NSEvent.ModifierFlags(
                rawValue: UInt(chord.modifiers.eventFlags.rawValue)
            )
        )
    }
}
