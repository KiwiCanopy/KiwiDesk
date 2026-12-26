import KiwiDeskCore
import SwiftUI

/// What an app card's rows need to stand on one line: icon, name and
/// action, each in a column of its own, then the row's right half.
/// One decision per card, so its rows never mix (#4152 ▸ owner).
struct AppRowFit: Equatable {
    /// The widest name and the widest action drawn.
    var name: CGFloat
    var action: CGFloat

    static let gap: CGFloat = 8
    /// What the action menu draws beside its text: its insets and
    /// the arrow (`AppRowOneLineTests` ▸ `chromeCoversTheMenu`).
    static let menuChrome: CGFloat = 26

    /// The names' column where a card interior of `width` holds one
    /// line beside a right half of `trailing`, nil where the actions
    /// go under the names. One line until both are known.
    func nameColumn(in width: CGFloat?, trailing: CGFloat?) -> CGFloat? {
        guard let width, let trailing else { return name }
        return need(trailing: trailing) <= width ? name : nil
    }

    func need(trailing: CGFloat) -> CGFloat {
        // Three gaps: the row's spacer stands between two of its own.
        SettingsMetrics.appRuleIdentityInset + name + action + trailing
            + 3 * Self.gap
    }
}

@MainActor
extension AppRowFit {
    init(names: [String], actions: [String]) {
        name = Self.nameWidth(names)
        action =
            (actions.map { GestureRowFit.width($0) }.max() ?? 0)
            + Self.menuChrome
    }

    /// The widest of `names` as `AppPickerRowLabel` draws one.
    static func nameWidth(_ names: [String]) -> CGFloat {
        let medium = NSFont.systemFont(
            ofSize: NSFont.systemFontSize,
            weight: .medium
        )
        return names.map { GestureRowFit.width($0, font: medium) }.max() ?? 0
    }
}

extension ApplicationsGroup {
    /// The names' column, nil while the card's actions stand under
    /// them (`AppRowFit`).
    var nameColumn: CGFloat? {
        let rows = bindings.filter(Self.isAppRow)
        return AppRowFit(
            names: rows.map(Self.appName),
            actions: rows.map { Self.actionLabel(Self.action($0)) }
        )
        .nameColumn(
            in: rowWidth,
            trailing: rows.compactMap { trailingWidths[$0.id] }.max()
        )
    }
}
