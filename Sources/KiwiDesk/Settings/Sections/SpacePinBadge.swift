import KiwiDeskCore

/// Display pin badge resolution for space rows (#678 Phase 3).
/// The connected/offline split is the GUI face of
/// `SpacePlacement.Resolution.pinned` vs `.pinnedAbsent` — it
/// asks the placement resolver's own question, so the two cannot
/// disagree about whether a pin is live.
enum SpacePinBadge: Equatable {
    case none
    case pinned(displayName: String)
    case offline

    /// Resolves display pin status against connected display
    /// fingerprints; `pin` is an area key, and `name` takes the
    /// fingerprint of the screen it names (#4337).
    static func resolve(
        pin: String?,
        connectedFingerprints: Set<String>,
        name: (String) -> String
    ) -> SpacePinBadge {
        guard let pin, !pin.isEmpty else { return .none }
        return ScreenAreaKey.isConnected(pin, among: connectedFingerprints)
            ? .pinned(
                displayName: name(ScreenAreaKey(parsing: pin).fingerprint)
            )
            : .offline
    }
}
