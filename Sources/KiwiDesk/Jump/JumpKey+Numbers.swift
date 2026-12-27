import AppKit
import KiwiDeskCore

extension JumpKey {
    /// What a key presses on `scope`, in `JumpPanel.key(for:)`'s
    /// order, for the views that draw it: the `fresh` keys with a ⌘ of
    /// the opener's where the key reads one, then `fresh` where that
    /// picks or is Esc, else the keys `held` now.
    static func press(
        on scope: JumpScope,
        fresh: NSEvent.ModifierFlags,
        held: NSEvent.ModifierFlags,
        read: (NSEvent.ModifierFlags) -> JumpKey?
    ) -> JumpKey? {
        let command = read(fresh.union(held.intersection(.command)))
        if let command, command.readsHeldCommand(on: scope) {
            return command
        }
        let latched = read(fresh)
        if latched?.picks == true || latched == .escape { return latched }
        return read(held)
    }

    /// What a digit picks on `scope`, nil where it does nothing, so a
    /// ⌘ number shows only while its press acts (#4274). One that
    /// acts through the opener's ⌘ alone stays unnumbered, save on
    /// the sides that read that ⌘ as held.
    static func number(
        on scope: JumpScope,
        fresh: NSEvent.ModifierFlags,
        held: NSEvent.ModifierFlags
    ) -> JumpKey? {
        let key = press(on: scope, fresh: fresh, held: held) {
            of(
                keyCode: UInt16(digitRows[0]),
                modifiers: $0,
                scope: scope,
                naming: false
            )
        }
        guard let key,
            fresh.contains(.command) || key.readsHeldCommand(on: scope)
        else { return nil }
        switch key {
        case .quick(_, moveHere: false), .quickSwap, .clipboard(.quick):
            return key
        // The other sides move nothing here (#2309 ruling 4).
        case .quick(_, moveHere: true):
            return scope == .windows ? key : nil
        default:
            return nil
        }
    }
}

extension JumpInput {
    /// `JumpKey.number(on:fresh:held:)` for the keys held now.
    func number(on scope: JumpScope) -> JumpKey? {
        JumpKey.number(
            on: scope,
            fresh: pickModifiers,
            held: pressedModifiers
        )
    }
}
