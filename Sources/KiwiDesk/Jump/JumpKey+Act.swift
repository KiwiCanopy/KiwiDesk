import AppKit
import KiwiDeskCore

extension JumpAct {
    /// The letter ⌘ joins.
    var letter: String {
        switch self {
        case .quit: "q"
        case .hide: "h"
        case .close: "w"
        }
    }
}

/// ⌘Q, ⌘H and ⌘W on Windows and Desktops (#3951).
extension JumpKey {
    /// What ⌘ with `letter` does to the selection, nil for any other
    /// chord. Read by the letter the layout types, never by key code:
    /// a French keyboard's Q key types A.
    static func act(
        letter: String?,
        modifiers: NSEvent.ModifierFlags,
        scope: JumpScope,
        naming: Bool
    ) -> JumpKey? {
        let held = modifiers.intersection(
            [.shift, .command, .option, .control]
        )
        guard held == .command, !naming,
            scope == .windows || scope == .desktops
        else { return nil }
        return JumpAct.allCases.first { $0.letter == letter }.map {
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
