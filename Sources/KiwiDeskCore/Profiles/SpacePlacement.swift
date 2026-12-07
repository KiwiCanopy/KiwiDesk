import Foundation

/// The single space→display precedence (#36): a pin, else the main
/// screen (#3805) — a Space with no pin follows main. Runtime and the
/// GUI pictures both resolve through this one pure function, so they
/// cannot drift.
public enum SpacePlacement {
    /// Resolution result for a space's display placement.
    public enum Resolution: Equatable, Sendable {
        /// Pinned to a connected display.
        case pinned(Display)
        /// Pinned to a disconnected display: placement falls
        /// back to main, the pin (user intent) is preserved for
        /// editing UIs.
        case pinnedAbsent(intent: String, fallback: Display)
        /// No pin: follows the active main display.
        case main(Display)

        /// The display the space effectively lands on.
        public var display: Display {
            switch self {
            case .pinned(let display),
                .pinnedAbsent(intent: _, fallback: let display),
                .main(let display):
                return display
            }
        }
    }

    /// Resolves target display for a space. Nil only when no display
    /// is connected — otherwise resolution is total.
    public static func resolve(
        space: SpaceID,
        pins: [SpaceID: String],
        displays: [Display],
        mainID: DisplayID?
    ) -> Resolution? {
        guard !displays.isEmpty else { return nil }
        let main =
            displays.first { $0.id == mainID }
            ?? PositionalDisplays.ordered(
                displays,
                mainID: mainID
            )[0]
        guard let pin = pins[space] else { return .main(main) }
        // A pin may name an area (#3517): its screen is the key's
        // fingerprint; the area is the caller's to place in.
        let screen = ScreenAreaKey(parsing: pin).fingerprint
        if let pinned = displays.first(where: {
            $0.fingerprint == screen
        }) {
            return .pinned(pinned)
        }
        return .pinnedAbsent(intent: pin, fallback: main)
    }
}
