import AppKit
import KiwiDeskCore
import SwiftUI

/// Whether a rule card's rows hold the app's name and its rule on one
/// line, or the rule goes under the name. One decision per card, so
/// its rows never mix (#4152 ▸ lane 8, `AppRuleRowFitTests`).
struct AppRuleRowFit: Equatable {
    /// The widest scope label drawn, nil where the card draws none.
    var scope: CGFloat?
    /// The widest value: a row's Space, or which windows float.
    var value: CGFloat
    /// The profile button's column, 0 where the page offers none.
    var reach: CGFloat

    static let gap = SettingsMetrics.appRuleColumnSpacing
    /// What a value's menu draws beside its text.
    static let menuChrome = AppRowFit.menuChrome

    /// Whether the rules go under the names in a card interior of
    /// `width`; one line until it is known. Counted a little over
    /// what a row draws, so no row on one line widens the page.
    func stacks(in width: CGFloat?) -> Bool {
        guard let width else { return false }
        let cell = scope == nil ? 0 : SettingsMetrics.appRuleScopeColumn
        return SettingsMetrics.appRuleIdentityColumn + Self.gap
            + rest(cell) + value > width
    }

    /// The scope cell's one width across the card's rows. Under the
    /// names it gives what no label needs to the value beside it.
    func scopeColumn(stacked: Bool) -> CGFloat {
        guard stacked, let scope else {
            return SettingsMetrics.appRuleScopeColumn
        }
        return min(
            scope + SettingsMetrics.appRuleScopeChrome,
            SettingsMetrics.appRuleScopeColumn
        )
    }

    /// The longest value a row under its name draws whole in a card
    /// interior of `interior`; a longer one is cut in its middle.
    func stackedValue(in interior: CGFloat) -> CGFloat {
        let cell = scope == nil ? 0 : scopeColumn(stacked: true)
        return interior - Self.stackedInset - rest(cell)
    }

    /// Where the rule starts under a name: its menu's text at the
    /// name's edge.
    static let stackedInset =
        SettingsMetrics.appRuleIdentityInset - SettingsMetrics.menuTextInset

    /// All a rule draws beside its value's text, a scope cell `cell`
    /// wide included.
    private func rest(_ cell: CGFloat) -> CGFloat {
        let columns = (cell > 0 ? 1 : 0) + (reach > 0 ? 1 : 0)
        // The spacer stands between two gaps and is one itself.
        return cell + Self.menuChrome + reach
            + AppRuleDeleteButton.columnWidth
            + CGFloat(columns + 3) * Self.gap
    }
}

@MainActor
extension AppRuleRowFit {
    init(
        scopes: [String]? = nil,
        values: [String],
        readings: [RuleReachReading?]
    ) {
        scope = scopes.map { labels in
            Self.widest(
                labels.map {
                    MenuTitleFit.middle(
                        $0,
                        width: SettingsMetrics.appRuleScopeLabel
                    )
                }
            )
        }
        value = Self.widest(values)
        let drawn = readings.contains { $0 != nil }
        reach = drawn ? GestureRowColumns.reach(readings) : 0
    }

    private static func widest(_ texts: [String]) -> CGFloat {
        texts.map { GestureRowFit.width($0, font: MenuTitleFit.font) }
            .max() ?? 0
    }
}

/// A rule row's two halves: beside each other, or the rule under the
/// name (`AppRuleRowFit`). `AnyLayout` keeps an open popover's anchor
/// across the two.
struct AppRuleRowLayout<Name: View, Rule: View>: View {
    let stacked: Bool
    @ViewBuilder let name: Name
    @ViewBuilder let rule: Rule

    var body: some View {
        let layout =
            stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(
                HStackLayout(
                    alignment: .firstTextBaseline,
                    spacing: AppRuleRowFit.gap
                )
            )
        layout {
            name
            HStack(
                alignment: .firstTextBaseline,
                spacing: AppRuleRowFit.gap
            ) { rule }
            .padding(.leading, stacked ? AppRuleRowFit.stackedInset : 0)
        }
        .font(.callout)
    }
}

extension AppRulesSection {
    /// What the page's own width leaves a card's rows, less an
    /// always-visible scroll bar's room.
    var cardInterior: CGFloat? {
        (scrollerBound ?? pageWidth).map {
            SettingsShellWidth.cardInterior(page: $0)
        }
    }

    var spaceFit: AppRuleRowFit {
        let rows = spaceGroups.flatMap { $0 }
        return AppRuleRowFit(
            scopes: rows.map {
                AppRuleSpaceRow.scopeLabel(of: $0, in: model.config)
            },
            values: rows.map {
                SpaceRuleRows.space(of: $0, in: model.config)?.raw ?? ""
            },
            readings: showsReach
                ? rows.map {
                    $0.fragment == nil
                        ? model.spaceReach($0.app)
                        : model.titledSpaceReach($0.key)
                } : []
        )
    }

    var floatFit: AppRuleRowFit {
        AppRuleRowFit(
            values: AppRuleFloatRow.values,
            readings: showsReach
                ? floatApps.map {
                    model.floatReach($0, describe: SettingsModel.floatWords)
                } : []
        )
    }
}
