import AppKit
import KiwiDeskCore

/// The modifiers the last-app shortcut was pressed with, which pick
/// once all of them are let go (#3964).
struct JumpRelease: Equatable {
    /// ⌃⌥⇧⌘ of the shortcut, as a key event names them.
    let keys: NSEvent.ModifierFlags
    /// Whether the shortcut holds KiwiDesk's own Hyper, which no
    /// event flag spells (#1870).
    let hyper: Bool
    private let modifiers: HotkeyModifiers
    /// The same keys as the footer draws them.
    @MainActor var glyphs: String { ChordGlyphs.modifiers(modifiers) }

    /// nil where nothing stays held: a bare key, a modifier tap, or
    /// no chord at all.
    init?(_ combo: KeyCombo?) {
        guard let combo, !combo.isTap else { return nil }
        let modifiers = combo.modifiers.unsided
        guard !modifiers.isEmpty else { return nil }
        keys = NSEvent.ModifierFlags(
            rawValue: UInt(modifiers.eventFlags.rawValue)
        )
        hyper = modifiers.contains(.hyper)
        self.modifiers = modifiers
    }

    /// Whether any of them is still down. A ⇧ added to step back is
    /// none of them.
    func isHeld(_ flags: NSEvent.ModifierFlags, hyperHeld: Bool) -> Bool {
        !flags.isDisjoint(with: keys) || (hyper && hyperHeld)
    }
}

extension JumpModel {
    /// Letting go of the last of the shortcut's keys does what ↩ does,
    /// whatever else is held; with nothing selected KiwiHub closes.
    func noteRelease(_ flags: NSEvent.ModifierFlags, hyperHeld: Bool) {
        guard !leaving, let release,
            !release.isHeld(flags, hyperHeld: hyperHeld)
        else { return }
        stayOpen()
        guard let index = list.selection else { return onClose() }
        pick(index, .jump)
    }

    /// From here on letting go does nothing and ↩ picks.
    func stayOpen() {
        if release != nil { release = nil }
    }
}
