import KiwiDeskCore

/// Gaps & Borders row and container gate resolver (#678 Phase 3, 2026-08-03).
struct GapsBordersGates {
    let settings: TilingSettings

    /// Why a row or container is inert (`GapsBordersGateHelp`).
    enum InertReason: Hashable, CaseIterable {
        case borderOff
        /// A gap's "Focus border width" reads a border that is off —
        /// its own sentence, since "these settings" names the Focus
        /// Border card's rows (#1360, #4608).
        case gapBorderOff
        case glowOff
    }

    /// Container-level gate reason.
    func containerReason(
        for container: SettingsContainer
    ) -> InertReason? {
        switch container {
        case .focusBorder:
            return settings.borderStyle.enabled ? nil : .borderOff
        default:
            return nil
        }
    }

    /// Row-level gate reason inside a live block.
    func inertReason(for key: SettingKey) -> InertReason? {
        guard key.placement.gate != nil else { return nil }
        switch key {
        case .borders(.borderGlowSize),
            .borders(.borderGlowSizeAuto):
            guard settings.borderStyle.enabled else { return nil }
            return settings.borderStyle.glow ? nil : .glowOff
        case .gaps(.outerBorder):
            return Self.gapBorderReason(
                for: .outer,
                in: settings.gapsGlobal,
                style: settings.borderStyle
            )
        case .gaps(.innerBorder):
            return Self.gapBorderReason(
                for: .inner,
                in: settings.gapsGlobal,
                style: settings.borderStyle
            )
        default:
            // A gated key with no arm is a bug — fail loud in
            // debug, fail-OPEN in release so a shipped Settings
            // window never locks a row it cannot reason about
            // (mirrors `LayoutDefaultsGates`).
            assertionFailure(
                "unhandled Gaps & Borders gate: \(key.id)"
            )
            return nil
        }
    }

    /// Masters that answer `followersDiffer` — the census of who
    /// acknowledges (`MasterDivergenceRegisterTests`); a master
    /// here carries no census gate.
    static let acknowledged: Set<SettingKey> = [
        .gaps(.outer),
        .gaps(.inner),
    ]

    /// Gated rows answered by this resolver (`everyGatedRowIsResolved`).
    static let resolved: Set<SettingKey> = [
        .borders(.borderGlowSize),
        .borders(.borderGlowSizeAuto),
        .gaps(.outerBorder),
        .gaps(.innerBorder),
    ]

    /// Declared-but-answered-elsewhere set.
    static let resolvedElsewhere: Set<SettingKey> = []

    /// True if the values a MASTER row writes currently disagree.
    /// Deliberately NOT an `InertReason`: dimmed means "takes no
    /// input" on every channel, so a master stays live and
    /// acknowledges through its `?` — the first edit converges
    /// its followers (#1383). Routed through `acknowledged` so an
    /// arm added without joining the register is dead, not live.
    func followersDiffer(for key: SettingKey) -> Bool {
        guard Self.acknowledged.contains(key) else { return false }
        switch key {
        case .gaps(.outer):
            return settings.gapsGlobal.differs(.outer)
        case .gaps(.inner):
            return settings.gapsGlobal.differs(.inner)
        default:
            return false
        }
    }

    /// Why a gap's "Focus border width" box takes no click: an
    /// unchecked one waits on the border. A checked one stays live
    /// with the border off, so it can still be unchecked (#4608).
    static func gapBorderReason(
        for group: GapGroup,
        in setting: GapSetting,
        style: BorderStyle
    ) -> InertReason? {
        style.enabled || setting.follows(group) ? nil : .gapBorderOff
    }
}
