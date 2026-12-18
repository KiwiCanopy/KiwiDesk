import AppKit
import KiwiDeskCore

/// The KiwiHub chords the keyboard tap takes ahead of macOS, each
/// handed to the panel as the press it was, so its latch and an
/// input method's composition still read it.
extension JumpPanelController {
    /// The Desktop overview's ⌃↩, which macOS answers as "Show
    /// contextual menu" (#3761).
    func deliverFollowChord() {
        deliver(
            KeyCombo(
                keyCode: UInt32(JumpKey.returnKey),
                modifiers: .control
            ),
            characters: "\r",
            on: .desktops
        )
    }

    /// The app strip's back key, where it is ⇧⌘⇥ (#3136); held, it
    /// steps on as ⇧⌥⇥ does.
    func deliverBackChord(repeated: Bool) {
        guard let back = panel?.back() else { return }
        deliver(back, characters: "\u{19}", repeated: repeated, on: .windows)
    }

    private func deliver(
        _ chord: KeyCombo,
        characters: String,
        repeated: Bool = false,
        on scope: JumpScope
    ) {
        guard isOpen, let panel, currentModel?.scope == scope,
            let event = NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: NSEvent.ModifierFlags(
                    rawValue: UInt(chord.modifiers.eventFlags.rawValue)
                ),
                timestamp: 0,
                windowNumber: panel.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: repeated,
                keyCode: UInt16(chord.keyCode)
            )
        else { return }
        panel.sendEvent(event)
    }
}

extension JumpPanel: KiwiHubSideReporting {
    var kiwiHubSide: KiwiHubSide? { scope() }
    var kiwiHubBack: KeyCombo? { scope() == .windows ? back() : nil }
}
