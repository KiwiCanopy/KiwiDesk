import Foundation

/// What a profile write records beside the screens: live's, or a
/// Settings draft's before it is live.
struct ProfileCapture: Equatable {
    var settings: TilingSettings
    var spaces: [SpaceID]
    var modes: [SpaceID: LayoutMode]
    var fallbackSpace: SpaceID?
    /// Keyed by fingerprint, as the runtime keys them.
    var pins: [SpaceID: String]
    /// The stored layer alone, never a session declaration.
    var lineups: [Lineup]?
}

/// `claimant` holds a screen setup, and `holder` could not be told
/// that it lost it (#4072). The claim stops at the first profile that
/// fails, so more than one may still hold the setup; `released` had
/// already given it up.
public struct ProfileClaimFailed: Error, CustomStringConvertible {
    public let claimant: String
    public let holder: String
    public let released: [String]
    public let cause: any Error

    public var description: String {
        "'\(claimant)' is stored, but its screens stay with "
            + "'\(holder)' too: \(cause)"
            + (released.isEmpty
                ? "" : " (taken from: \(released.joined(separator: ", ")))")
    }
}

extension Result where Success == [String], Failure == ProfileClaimFailed {
    /// The profiles that lost the setup, also where the claim stopped.
    var released: [String] {
        switch self {
        case .success(let released): released
        case .failure(let claim): claim.released
        }
    }
}

extension KiwiCore {
    /// The live state as a write of `name` records it. `modes` as in
    /// `persistProfile(named:modes:)`.
    func liveCapture(
        modes overrides: [SpaceID: LayoutMode]?,
        name: String
    ) -> ProfileCapture {
        // A save over an existing file takes no heal seed (#3807).
        let extra = declaredTemporaries(modes: overrides, name: name)
        let captured = capturedSpaces(alsoOf: extra)
        let spaces = captured.map(\.id)
        // A caller's modes are filtered to the captured Spaces
        // here, so no capture site can save a held one (#1507).
        let modes =
            overrides?.filter { spaces.contains($0.key) }
            ?? Dictionary(
                uniqueKeysWithValues: captured.map { ($0.id, $0.mode) }
            )
        return ProfileCapture(
            settings: tiler.settings,
            spaces: spaces,
            modes: modes,
            fallbackSpace: fallbackSpace,
            pins: capturedPins(alsoOf: extra),
            lineups: capturedLineups
        )
    }

    /// What `liveCapture` reads once `config` is applied: its Spaces,
    /// then a captured one only its modes or pins still name.
    func draftCapture(_ config: GuiConfig) -> ProfileCapture {
        let listed = SpaceID.deduplicated(config.spaces)
        let named = Set(config.spaceModes.keys)
            .union(config.spacePins.keys)
            .subtracting(listed)
        let spaces =
            listed.filter { state.heldSpaces[$0] == nil }
            + capturedSpaces.map(\.id).filter { named.contains($0) }
        return ProfileCapture(
            settings: config.settings,
            spaces: spaces,
            modes: config.modes(for: spaces),
            fallbackSpace: config.fallbackSpace.flatMap {
                listed.contains($0) ? $0 : nil
            },
            pins: runtimePins(config.spacePins)
                .filter { spaces.contains($0.key) },
            lineups: config.lineups.isEmpty ? nil : config.lineups
        )
    }
}
