/// Derives which channel conveys a gated row's disabled reason (#527, #815,
/// GreyOutAnchorTests, GateReasonPlacementTests).
enum GateReasonPlacement {
    /// Delivery channel for a gated row's explanation.
    enum Channel: Hashable {
        /// Gating control or condition is visible in the same container.
        case adjacent
        /// Gating control lives on another destination.
        case remote
        /// Gating condition requires an inline explanation (#815).
        case inline
    }

    /// Whether this row's gate needs its reason drawn inline.
    static func owesInlineReason(
        _ key: SettingKey,
        placement: (SettingKey) -> SettingPlacement = {
            $0.placement
        }
    ) -> Bool {
        channel(key, placement: placement) == .inline
    }

    /// Channel for the row's reason, or nil if ungated.
    static func channel(
        _ key: SettingKey,
        placement: (SettingKey) -> SettingPlacement = {
            $0.placement
        }
    ) -> Channel? {
        let row = placement(key)
        guard let gate = row.gate, let area = row.area else {
            return nil
        }
        switch gate {
        case .setting, .anyOf:
            let owners = gate.settings.map(placement)
            if owners.contains(where: {
                $0.area == area && $0.container == row.container
                    && $0.tier.visibilityRank
                        <= row.tier.visibilityRank
            }) {
                return .adjacent
            }
            if owners.allSatisfy({ $0.area != area }) {
                return .remote
            }
            return .inline
        case .runtime(let condition):
            guard condition.greys else { return nil }
            return condition.causeIsOnSurface ? .adjacent : .inline
        case .runtimeAnyOf(let conditions):
            guard conditions.contains(where: \.greys) else {
                return nil
            }
            return conditions.filter(\.greys)
                .allSatisfy(\.causeIsOnSurface)
                ? .adjacent : .inline
        }
    }
}

extension SettingTier {
    /// Relative distance to see a row at this tier (lower is nearer).
    var visibilityRank: Int {
        switch self {
        case .atRest: return 0
        case .immediate, .showMore: return 1
        case .luaOnly, .internalOnly, .outsideSettings:
            return .max
        }
    }
}

extension SettingRuntimeGate {
    /// Whether this condition greys a row or gates drawing entirely.
    var greys: Bool {
        switch self {
        case .editingStoredProfile, .screenCountMismatch,
            .loginItemServiceStatus, .autoStartServiceLoaded,
            .runningCopyTranslocated,
            .automaticInstallUnavailable, .luaOwnsConfig,
            .noBarHides, .noHandleRests, .noBarShows,
            .nothingRevealsMaximized, .focusBorderOff,
            .spaceHasNoOverrides, .oneAreaConnected,
            .reduceMotion,
            .reduceTransparency,
            .noBindingStore, .defaultsToRestore, .noPanSwipe,
            .clipboardOff, .clipboardSettingsUnreadable,
            .desktopsSideOff:
            return true
        case .orphanPinsExist, .screensDisconnected,
            .paletteGlowPairing, .lookReplacedUnsavedColors,
            .luaImportAvailable,
            .layersExist, .liquidGlassUnavailable,
            .desktopBridgeAbsent,
            .trackInUse:
            return false
        }
    }

    /// Whether the gating condition is visible on the current surface
    /// (GateReasonPlacementTests).
    var causeIsOnSurface: Bool {
        switch self {
        case .spaceHasNoOverrides:
            return true
        case .reduceMotion, .reduceTransparency,
            .loginItemServiceStatus, .autoStartServiceLoaded,
            .runningCopyTranslocated,
            .automaticInstallUnavailable, .noBindingStore,
            .luaOwnsConfig:
            return false
        case .noBarHides:
            // The bars' values sit above it, but not that a reveal
            // needs a hiding bar (owner ruling, 2026-10-21).
            return false
        case .noHandleRests:
            // Show sits above it, but not the Pocket's handle or the
            // maximized reveal (#3451).
            return false
        case .noBarShows, .focusBorderOff, .nothingRevealsMaximized:
            // Their causes are on other pages (#3089, #3346).
            return false
        case .defaultsToRestore:
            // Nothing on the surface says the default layer
            // matches the shipped set (#3074).
            return false
        case .noPanSwipe:
            // The rows above show the bindings, not that long swipes
            // need a focus or walk swipe (#3369).
            return false
        case .clipboardOff, .clipboardSettingsUnreadable:
            // The switch is a row of the card above, and nothing
            // shows a file that does not read (#4167).
            return false
        case .desktopsSideOff:
            // Its switch is a row of the card above (#4460).
            return false
        case .oneAreaConnected:
            // Nothing in the Lineups card says it counts areas
            // (#3821).
            return false
        case .editingStoredProfile, .screenCountMismatch:
            return true
        case .orphanPinsExist, .screensDisconnected,
            .paletteGlowPairing, .lookReplacedUnsavedColors,
            .luaImportAvailable,
            .layersExist, .liquidGlassUnavailable,
            .desktopBridgeAbsent,
            .trackInUse:
            return true
        }
    }
}
