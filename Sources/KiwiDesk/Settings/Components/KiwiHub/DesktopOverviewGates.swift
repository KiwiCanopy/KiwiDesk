import KiwiDeskCore

/// Resolves the Desktop overview card's gates (#4460).
struct DesktopOverviewGates {
    /// Whether `gui.json` owns the config.
    let guiManaged: Bool
    /// Whether KiwiHub's Desktops side is on.
    let isSideOn: Bool

    enum InertReason: Hashable, CaseIterable {
        case luaOwned
        case sideOff
    }

    static let resolved: Set<SettingKey> = Set(KiwiHubRowOrder.overview)

    /// `init.lua` first: turning the side on here changes nothing
    /// under it.
    func inertReason(for key: SettingKey) -> InertReason? {
        guard Self.resolved.contains(key) else {
            assertionFailure("DesktopOverviewGates does not own \(key.id)")
            return nil
        }
        guard guiManaged else { return .luaOwned }
        return isSideOn ? nil : .sideOff
    }
}

@MainActor
enum DesktopOverviewGateHelp {
    static func sentence(
        for reason: DesktopOverviewGates.InertReason
    ) -> String {
        switch reason {
        case .luaOwned: GeneralGateHelp.sentence(for: .luaOwned)
        case .sideOff: KiwiHubSideWords.turnOn(.desktops)
        }
    }
}
