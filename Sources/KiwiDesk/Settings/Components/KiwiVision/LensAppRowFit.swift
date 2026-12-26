import SwiftUI

/// Whether a lens's app rows hold name and controls on one line. One
/// decision per card, so its rows never mix (#4152 ▸ lane 8).
struct LensAppRowFit: Equatable {
    /// The widest app name drawn.
    var name: CGFloat

    static let gap: CGFloat = 6
    /// Where a name starts, and the controls under it.
    static let nameInset = SettingsMetrics.appRuleIdentityInset

    /// Whether controls `controls` wide and the trash after them go
    /// under the names in a card interior of `width`; one line until
    /// all three are known.
    func stacks(
        in width: CGFloat?,
        controls: CGFloat?,
        trash: CGFloat?
    ) -> Bool {
        guard let width, let controls, let trash else { return false }
        // The spacer stands between two gaps, the trash after a third.
        return Self.nameInset + name + controls + trash + 3 * Self.gap
            > width
    }
}

@MainActor
extension LensAppRowFit {
    init(names: [String]) {
        name = AppRowFit.nameWidth(names)
    }
}
