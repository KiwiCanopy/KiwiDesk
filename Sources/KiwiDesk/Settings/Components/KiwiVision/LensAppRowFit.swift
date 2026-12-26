import AppKit
import SwiftUI

/// Whether a lens's app rows hold name and controls on one line. One
/// decision per card, so its rows never mix (#4152 ▸ lane 8).
struct LensAppRowFit: Equatable {
    /// The widest app name drawn.
    var name: CGFloat

    static let gap: CGFloat = 6
    /// Where a name starts, and the controls under it.
    static let nameInset = AppIconCache.side + gap

    /// Whether controls `controls` wide go under the names in a card
    /// interior of `width`; one line until both are known.
    func stacks(in width: CGFloat?, controls: CGFloat?) -> Bool {
        guard let width, let controls else { return false }
        // The row's spacer stands between two gaps of its own.
        return Self.nameInset + name + controls + 2 * Self.gap > width
    }
}

@MainActor
extension LensAppRowFit {
    init(names: [String]) {
        let medium = NSFont.systemFont(
            ofSize: NSFont.systemFontSize,
            weight: .medium
        )
        name =
            names.map { GestureRowFit.width($0, font: medium) }.max() ?? 0
    }
}
