import AppKit
import KiwiDeskCore

extension JumpAct {
    /// The letter ⌘ joins.
    var letter: String {
        switch self {
        case .quit: "q"
        case .hide: "h"
        case .close: "w"
        case .minimize: "m"
        }
    }

    /// What ⌘ with `letter` does, nil for any other chord. Read by the
    /// letter the layout types, never by key code: a French keyboard's
    /// Q key types A.
    static func of(
        letter: String?,
        modifiers: NSEvent.ModifierFlags
    ) -> JumpAct? {
        guard modifiers.intersection(OpenerModifiers.all) == .command
        else { return nil }
        return allCases.first { $0.letter == letter }
    }
}

/// ⌘Q, ⌘H, ⌘W and ⌘M on Windows and Spaces (#3951).
extension JumpKey {
    /// `JumpAct.of` on a side with a window to act on.
    static func act(
        letter: String?,
        modifiers: NSEvent.ModifierFlags,
        scope: JumpScope,
        naming: Bool
    ) -> JumpKey? {
        guard !naming, scope == .windows || scope == .spaces
        else { return nil }
        return JumpAct.of(letter: letter, modifiers: modifiers).map {
            .act($0)
        }
    }

    /// The letter `event` names as a ⌘ chord: read with ⌘ down, so a
    /// Cyrillic layout answers the Latin letter its menus show. With
    /// ⌥, ⌃ or ⇧ also down it is read with ⌘ alone through
    /// `commandOnly`, so the opener's still-held ⌥ cannot turn ⌘W
    /// into ∑ (#3951).
    static func letter(
        of event: NSEvent,
        commandOnly: (NSEvent) -> String? = {
            $0.characters(byApplyingModifiers: .command)
        }
    ) -> String? {
        let extra = event.modifierFlags.intersection(
            [.option, .control, .shift]
        )
        guard !extra.isEmpty else { return event.characters?.lowercased() }
        return commandOnly(event)?.lowercased()
    }
}
