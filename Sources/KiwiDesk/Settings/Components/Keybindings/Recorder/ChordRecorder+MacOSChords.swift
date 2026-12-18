import AppKit
import KiwiDeskCore

extension ChordRecorder {
    /// Asks for the chords macOS would answer before this app's
    /// monitor hears them (⌘⇥, ⇧⌘⇥, ⌘Space: #3136); nil lets go.
    typealias TakeMacOSChords =
        @MainActor ((@MainActor (KeyCombo) -> Void)?) -> Void

    /// One of them was pressed: read as any key press is, Hyper and
    /// the sides as they were then. It is recorded once ⌘ is let go:
    /// recording lets the chords go, and a held key's next repeat
    /// would reach macOS.
    func heard(_ chord: KeyCombo) {
        feedTap(.key)
        let code = UInt16(chord.keyCode)
        suppressedKeyUps.insert(code)
        let combo = Self.combo(
            keyCode: code,
            flags: NSEvent.ModifierFlags(
                rawValue: UInt(chord.modifiers.eventFlags.rawValue)
            ),
            hyper: hyperHeld,
            sides: sides
        )
        guard let combo else { return }
        guard commandHeld() else { return finish(.chord(combo)) }
        waitingChord = combo
        if let parsed = KeyCombo.parse(combo) {
            onPreview(
                ChordGlyphs.render(parsed, layoutChar: LayoutKeyGlyph.char)
            )
        }
    }

    /// ⌘'s release while a chord waits for it; false for a change
    /// with none waiting.
    func recordsWaitingChord(_ flags: NSEvent.ModifierFlags) -> Bool {
        guard let combo = waitingChord else { return false }
        if !flags.contains(.command) { finish(.chord(combo)) }
        return true
    }
}
