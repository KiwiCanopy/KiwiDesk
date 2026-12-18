import AppKit
import KiwiDeskCore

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
        switch letter {
        case "q": return .act(.quit)
        case "h": return .act(.hide)
        case "w": return .act(.close)
        default: return nil
        }
    }

    /// The letter `event` names as a ⌘ chord: read with ⌘ down, so a
    /// Cyrillic layout answers the Latin letter its menus show. A
    /// modifier still held from the opener is left out, or ⌥⇥'s ⌥
    /// turns ⌘W into ∑.
    static func letter(of event: NSEvent) -> String? {
        let extra = event.modifierFlags.intersection(
            [.option, .control, .shift]
        )
        guard !extra.isEmpty else { return event.characters?.lowercased() }
        return event.characters(byApplyingModifiers: .command)?
            .lowercased()
    }
}
