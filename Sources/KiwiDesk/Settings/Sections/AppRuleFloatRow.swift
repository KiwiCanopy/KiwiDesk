import KiwiDeskCore
import SwiftUI

/// One row of the "Float" list: an app, and which of its windows
/// float (#1608). A title pattern's editor opens under THIS row,
/// so its scope sits under the one thing it governs.
struct AppRuleFloatRow: View {
    @ObservedObject var model: SettingsModel
    let app: String
    /// Whether the section draws the profile buttons (#1393).
    let showsReach: Bool
    /// The card's columns, and whether its rules stand under the
    /// names (#4152).
    let fit: AppRuleRowFit
    let stacked: Bool
    /// The app whose pattern editor is open, owned by the section
    /// so the row survives having no stored rule while it composes
    /// its first pattern (#1022).
    @Binding var composingTitles: String?
    let onDelete: (RuleRemoval) -> Void
    /// Target for restoring keyboard focus after deletion (#816).
    @FocusState.Binding var returningRow: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AppRuleRowLayout(stacked: stacked) {
                AppRuleIdentity(app: app, wraps: stacked)
            } rule: {
                floatMenu
                    // The row's focus destination (#816).
                    .focused($returningRow, equals: app)
                Spacer(minLength: SettingsMetrics.appRuleColumnSpacing)
                if showsReach, let reading {
                    RuleReachControl(
                        model: model,
                        family: .float,
                        app: app,
                        subject: KeybindingCatalog.displayName(
                            forBundleID: app
                        ),
                        reading: reading,
                        value: floatLabel
                    )
                    .frame(width: fit.reach, alignment: .leading)
                }
                AppRuleDeleteButton(
                    help: removeHelp,
                    sharedFrom: sharedFrom,
                    onDelete: onDelete
                )
                .disabled(scope == .never && !editingTitles)
            }
            if scope == .titled || editingTitles {
                WindowTitleEditor(
                    model: model,
                    patterns: titlePatterns,
                    app: app,
                    caption: L(
                        "app_rules.titled.caption",
                        "Windows whose title contains a pattern "
                            + "stay floating."
                    )
                ) { pending in
                    AppRuleMatchPreview(
                        model: model,
                        app: app,
                        pending: pending
                    )
                }
                .padding(.leading, editorInset)
            }
        }
    }

    /// The pattern editor hangs under the VALUE it qualifies, not
    /// the whole row.
    private var editorInset: CGFloat {
        stacked
            ? SettingsMetrics.appRuleIdentityInset
            : SettingsMetrics.appRuleIdentityColumn
                + SettingsMetrics.appRuleColumnSpacing
    }

    /// Two scopes and no "tiles" value: a row in this list floats,
    /// and the way to stop floating an app is the trash. The dash
    /// is a row whose last rule has just gone, for the frame the
    /// list still draws it.
    private var floatMenu: some View {
        Menu {
            Button(allLabel) { setAll() }
            Button(titledLabel) { openTitles() }
        } label: {
            AppRuleMenuLabel(text: floatLabel, chevron: false)
        }
        .menuStyle(.borderlessButton)
        .neutralMenuLabel()
        .fixedSize()
        .menuTriggerHover()
        .accessibilityLabel(L("app_rules.float", "Float"))
        .accessibilityValue(floatFacetLabel)
    }

    private var allLabel: String {
        AppRuleScopeWords.all
    }

    private var titledLabel: String {
        AppRuleScopeWords.titledItem
    }

    /// The resting VALUE drops the menu item's ellipsis, which
    /// promises further UI — right on the choice, wrong at rest.
    private static var restingTitledLabel: String {
        L("app_rules.float.scope.titled.resting", "Windows titled")
    }

    /// An open pattern editor reads as the titled value whatever
    /// the store holds, because that is the rule being composed.
    var floatLabel: String {
        if editingTitles { return Self.restingTitledLabel }
        switch scope {
        case .never: return L("app_rules.dash", "—")
        case .all: return allLabel
        case .titled: return Self.restingTitledLabel
        }
    }

    /// The values a row can draw, which the card's fit counts whole,
    /// so picking the other one never moves the rows.
    static var values: [String] {
        [AppRuleScopeWords.all, restingTitledLabel]
    }

    /// The SPOKEN value. A dash reads as nothing aloud, so only
    /// the empty row differs from the drawn cell.
    var floatFacetLabel: String {
        scope == .never && !editingTitles
            ? L("app_rules.float.none", "Does not float")
            : floatLabel
    }

    var scope: FloatFacet {
        FloatFacet.current(model.config.floatRules, app: app)
    }

    private var reading: RuleReachReading? {
        model.floatReach(app, describe: SettingsModel.floatWords)
    }

    /// The edited profile, where the trash must ask: another
    /// profile uses this rule too.
    private var sharedFrom: RuleReachReading? {
        guard showsReach, let reading, reading.users.count > 1
        else { return nil }
        return reading
    }

    private var removeHelp: String {
        L("app_rules.float.remove.help", "Stop floating this app")
    }

    var titlesEditing: Binding<Bool> {
        Binding(
            get: { composingTitles == app },
            set: { composingTitles = $0 ? app : nil }
        )
    }

    private var editingTitles: Bool { composingTitles == app }

    // MARK: - Mutations (GUI assembles the colon syntax)

    /// The app's title patterns as `app:pattern` Float rules (the
    /// GUI assembles the colon syntax). A write drops the bare rule
    /// as the first pattern lands; the first pattern and the last
    /// one's removal keep the editor open (#1022), and no other write
    /// moves the section's one open composer.
    private var titlePatterns: Binding<[String]> {
        Binding(
            get: { FloatFacet.patterns(model.config.floatRules, app: app) },
            set: { patterns in
                let wasEmpty = FloatFacet.patterns(
                    model.config.floatRules,
                    app: app
                ).isEmpty
                model.config.floatRules = FloatFacet.settingPatterns(
                    patterns,
                    of: app,
                    in: model.config.floatRules
                )
                if wasEmpty || patterns.isEmpty {
                    titlesEditing.wrappedValue = true
                }
            }
        )
    }

    /// Opens the pattern editor WITHOUT clearing the float rule:
    /// a bare rule may be the row's only stored rule, and the
    /// first pattern written drops it (#1022).
    private func openTitles() {
        titlesEditing.wrappedValue = true
    }

    private func setAll() {
        titlesEditing.wrappedValue = false
        let others = FloatFacet.removingRules(
            of: app,
            from: model.config.floatRules
        )
        model.config.floatRules = others + [AppTitleRule.appKey(app)]
    }
}
