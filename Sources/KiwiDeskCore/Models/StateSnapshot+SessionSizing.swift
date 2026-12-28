import Foundation

/// The per-Desktop sizes an in-place capture carries (#2921).
extension StateSnapshot {
    /// A Space's sizes as the in-place capture reads them (#2921):
    /// every entry, and the set it draws now.
    public struct SessionSizing: Sendable {
        public var entries: [SessionSizingKey: SessionRatios]
        public var drawn: SessionRatios

        public init(
            entries: [SessionSizingKey: SessionRatios],
            drawn: SessionRatios
        ) {
            self.entries = entries
            self.drawn = drawn
        }
    }

    /// One Desktop's sizes for a Space under one arrangement
    /// (#2921); a nil `desktop` is the shared entry.
    public struct DesktopRatios: Codable, Sendable, Equatable {
        public var desktop: SkyLight.SpaceID?
        public var arrangement: HeldOrigin.Arrangement?
        public var ratios: SessionRatios

        public init(
            desktop: SkyLight.SpaceID?,
            arrangement: HeldOrigin.Arrangement?,
            ratios: SessionRatios
        ) {
            self.desktop = desktop
            self.arrangement = arrangement
            self.ratios = ratios
        }

        /// A stable order for the capture's list.
        var order: String {
            "\(desktop.map(String.init) ?? "")|"
                + (arrangement.map { String(describing: $0) } ?? "")
        }

        private enum CodingKeys: String, CodingKey {
            case desktop
            case arrangement
            case ratios = "session_ratios"
        }
    }
}
