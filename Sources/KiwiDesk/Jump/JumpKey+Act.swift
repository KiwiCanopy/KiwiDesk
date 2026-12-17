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

    /// The letter `event` types with ⌘ set aside, on the Latin
    /// layout macOS matches ⌘ chords on where the active one types
    /// no Latin letter.
    static func letter(of event: NSEvent) -> String? {
        let typed = event.charactersIgnoringModifiers?.lowercased()
        if let typed, typed.allSatisfy(\.isASCII) { return typed }
        return event.characters(byApplyingModifiers: .command)?
            .lowercased()
    }
}
