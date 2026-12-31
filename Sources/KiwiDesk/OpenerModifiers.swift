import AppKit

/// The modifiers still held from the shortcut that opened a panel:
/// none counts for a pick until it is let go (#3168). KiwiHub's and
/// the Space overview's one rule (#4528).
struct OpenerModifiers: Equatable {
    static let all: NSEvent.ModifierFlags = [
        .shift, .option, .command, .control,
    ]

    private(set) var stale: NSEvent.ModifierFlags = []

    /// The opener or a step fired with `flags` held.
    mutating func latch(_ flags: NSEvent.ModifierFlags) {
        stale = flags.intersection(Self.all)
    }

    /// `held` are down now: one let go is fresh from then on.
    mutating func note(_ held: NSEvent.ModifierFlags) {
        stale = stale.intersection(held)
    }

    /// `flags` without the stale ones.
    func fresh(_ flags: NSEvent.ModifierFlags) -> NSEvent.ModifierFlags {
        flags.subtracting(stale)
    }
}
