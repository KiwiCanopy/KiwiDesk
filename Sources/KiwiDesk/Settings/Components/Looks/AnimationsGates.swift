import KiwiDeskCore

/// Resolves the inert reasons of the Animations card's rows (#3238,
/// #4152 ▸ lane 4). macOS Reduce Motion is the card's container gate,
/// read from the environment there.
struct AnimationsGates {
    let settings: TilingSettings
    /// The speed preset's Off, app-wide.
    let animationsOff: Bool

    /// Why a row is inert; the first that holds wins.
    enum InertReason: Hashable {
        case speedOff
        case masterOff
    }

    func inertReason(for key: SettingKey) -> InertReason? {
        guard key.placement.gate != nil else { return nil }
        switch key {
        case .colours(.animationSpeed):
            // Lua ownership, answered by the row itself.
            return nil
        case .colours(.animationsMaster):
            return animationsOff ? .speedOff : nil
        case .colours(.animationsOnWindowResize),
            .colours(.animationsOnWindowSwap),
            .colours(.animationsOnRelayout),
            .colours(.animationsOnStateChange):
            if animationsOff { return .speedOff }
            return settings.animations.anyEnabled ? nil : .masterOff
        default:
            assertionFailure("unhandled Animations gate: \(key.id)")
            return nil
        }
    }

    static let resolved: Set<SettingKey> = [
        .colours(.animationsMaster),
        .colours(.animationsOnWindowResize),
        .colours(.animationsOnWindowSwap),
        .colours(.animationsOnRelayout),
        .colours(.animationsOnStateChange),
    ]

    /// The preset greys where init.lua owns the config, which
    /// `AnimationSpeedRow` draws with its sentence.
    static let resolvedElsewhere: Set<SettingKey> = [
        .colours(.animationSpeed)
    ]
}

/// The sentence for each reason; nil where the card says it already.
@MainActor enum AnimationsGateHelp {
    static func sentence(
        for reason: AnimationsGates.InertReason
    ) -> String? {
        switch reason {
        // The preset above the rows reads Off.
        case .speedOff: nil
        case .masterOff:
            L(
                "animations.needs_master",
                "Needs %1$@",
                MotionCard.masterLabel
            )
        }
    }
}
