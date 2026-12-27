import AppKit
import KiwiDeskCore

extension JumpKey {
    /// What a digit presses on `scope` under the keys held now, nil
    /// where it does nothing, so a ⌘ number shows only while its
    /// press acts (#4274). Read as `JumpPanel.key(for:)` reads it: a
    /// ⌘ of the opener's counts on the sides that take it, and no
    /// other `stale` key does.
    static func number(
        on scope: JumpScope,
        held: NSEvent.ModifierFlags,
        stale: NSEvent.ModifierFlags
    ) -> JumpKey? {
        let fresh = held.subtracting(stale)
        let latched = fresh.union(held.intersection(.command))
        if let key = number(on: scope, latched),
            key.readsHeldCommand(on: scope)
        {
            return key
        }
        return number(on: scope, fresh)
    }

    private static func number(
        on scope: JumpScope,
        _ held: NSEvent.ModifierFlags
    ) -> JumpKey? {
        let key = of(
            keyCode: UInt16(digitRows[0]),
            modifiers: held,
            scope: scope,
            naming: false
        )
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
    /// `JumpKey.number(on:held:stale:)` for the keys held now.
    func number(on scope: JumpScope) -> JumpKey? {
        JumpKey.number(
            on: scope,
            held: pressedModifiers,
            stale: staleModifiers
        )
    }
}
