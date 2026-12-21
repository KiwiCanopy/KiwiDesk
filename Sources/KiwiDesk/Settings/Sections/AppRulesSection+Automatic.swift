import KiwiDeskCore
import SwiftUI

/// App Rules ▸ Automatic floating (#2173), a behaviour card
/// (#4152 ▸ Ruling 9): the switch on its face, and the Tile list it
/// gates — its exceptions — behind its options row.
extension AppRulesSection {
    var automaticList: some View {
        BehaviourCard(
            SettingsCatalog.appRules.automaticList,
            symbol: "macwindow.on.rectangle",
            summary: AutoFloatWords.title,
            isOn: $model.config.floatAutomatically,
            help: AutoFloatWords.help
        ) {
            if showsReach, let reading = model.autoFloatReach() {
                RuleReachControl(
                    model: model,
                    family: .autoFloat,
                    app: RuleReachTable<Bool>.floatAutomaticallyKey,
                    subject: AutoFloatWords.cardTitle,
                    reading: reading,
                    value: AutoFloatWords.value(
                        model.config.floatAutomatically
                    )
                )
            }
        } options: {
            SettingsDisclosure(
                SettingsCatalog.appRules.tileExceptions,
                chrome: .behaviour,
                isExpanded: tileExceptionsExpansion,
                summary: AutoFloatWords.exceptionCount(tileApps.count)
            ) {
                tileExceptions
            } accessory: {
                HelpButton(
                    explanation: AutoFloatWords.tileHelp,
                    subject: AutoFloatWords.tileTitle
                )
            }
        }
    }

    /// Open on arrival while a Tile rule exists, then the user's.
    private var tileExceptionsExpansion: Binding<Bool> {
        Binding(
            get: {
                Self.exceptionsOpen(
                    chosen: tileExceptionsOpen,
                    rules: tileApps.count
                )
            },
            set: { tileExceptionsOpen = $0 }
        )
    }

    /// The user's own choice once made; until then open while a
    /// Tile rule exists, since config presence expands the surface.
    static func exceptionsOpen(chosen: Bool?, rules: Int) -> Bool {
        chosen ?? (rules > 0)
    }

    /// Greyed row by row while the switch is off: an app's identity
    /// and the add, never the trash or the reach, which still act
    /// for other profiles.
    @ViewBuilder private var tileExceptions: some View {
        if !automaticOn, !tileApps.isEmpty {
            Text(AutoFloatWords.offNote)
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        VStack(alignment: .leading, spacing: 8) {
            ForEach(tileApps, id: \.self) { app in
                AppRuleTileRow(
                    model: model,
                    app: app,
                    showsReach: showsReach,
                    dimmed: !automaticOn,
                    onDelete: { deleteTile(app, $0) },
                    returningRow: $returningTileRow
                )
                .rowAnchored(Self.anchor(.tile, app))
                Divider()
            }
        }
        .searchAnchored(
            SettingsCatalog.appRules.tileExceptions.children.tileList
        )
        AppSelector(
            role: .tile,
            name: $newTileApp,
            exclude: Set(tileApps),
            guessed: { model.core.guessedFloatApps() },
            onCommit: addTile
        )
        .modifier(
            GreyOut(active: !automaticOn, help: AutoFloatWords.offNote)
        )
        .searchAnchored(
            SettingsCatalog.appRules.tileExceptions.children.addTile
        )
    }

    private var automaticOn: Bool { gates.automaticFloats }

    /// Apps this list draws: every Tile rule the edited profile
    /// resolves.
    var tileApps: [String] {
        sortedByName(
            Set(model.config.tileRules.map(FloatGuess.normalizedRule))
        )
    }

    /// Tiles the picked app, then reveals and focuses its row
    /// (#3450).
    private func addTile(_ picked: String) {
        defer { newTileApp = "" }
        guard let app = normalized(picked, in: tileApps) else { return }
        model.config.tileRules.append(app)
        revealedRow = RowReveal(
            list: .tile,
            key: FloatGuess.normalizedRule(app)
        )
    }

    private func deleteTile(_ app: String, _ removal: RuleRemoval) {
        let neighbour = DeletionFocus.neighbour(after: app, in: tileApps)
        model.recordRemoval(.tile, app, removal)
        model.config.tileRules.removeAll {
            FloatGuess.normalizedRule($0) == app
        }
        returningTileRow = neighbour
    }
}

/// One row of the Tile list: an app, which profiles it reaches,
/// and the trash. Its identity dims while the checkbox is off, the
/// trash and the reach staying live for other profiles.
struct AppRuleTileRow: View {
    @ObservedObject var model: SettingsModel
    let app: String
    let showsReach: Bool
    let dimmed: Bool
    let onDelete: (RuleRemoval) -> Void
    @FocusState.Binding var returningRow: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(
                alignment: .firstTextBaseline,
                spacing: SettingsMetrics.appRuleColumnSpacing
            ) {
                AppRuleIdentity(app: app)
                    .modifier(
                        GreyOut(active: dimmed, help: AutoFloatWords.offNote)
                    )
                if showsReach, let reading = model.tileReach(app) {
                    RuleReachControl(
                        model: model,
                        family: .tile,
                        app: app,
                        subject: KeybindingCatalog.displayName(
                            forBundleID: app
                        ),
                        reading: reading,
                        value: AutoFloatWords.tiles
                    )
                }
                Spacer(minLength: SettingsMetrics.appRuleColumnSpacing)
                AppRuleDeleteButton(
                    help: AutoFloatWords.removeHelp,
                    sharedFrom: sharedFrom,
                    onDelete: onDelete
                )
                // The row's focus destination (#816).
                .focused($returningRow, equals: app)
            }
            if Self.floatsEveryWindow(app: app, config: model.config) {
                Text(AutoFloatWords.inert)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.warningInk)
                    .padding(.leading, SettingsMetrics.appRuleIdentityInset)
            }
        }
        .font(.callout)
    }

    /// A Float rule for every window of the app leaves nothing for
    /// this rule to tile — the Float list's own facet reading.
    static func floatsEveryWindow(app: String, config: GuiConfig) -> Bool {
        FloatFacet.current(config.floatRules, app: app) == .all
    }

    private var sharedFrom: RuleReachReading? {
        guard showsReach, let reading = model.tileReach(app),
            reading.users.count > 1
        else { return nil }
        return reading
    }
}

/// The card's words — one home for the rows, the diff readout and
/// the checklist. Computed per read (#1311).
@MainActor
enum AutoFloatWords {
    static var cardTitle: String {
        SettingsCatalog.appRules.automaticList.text
    }

    /// The shut options row's count of Tile rules.
    static func exceptionCount(_ count: Int) -> String {
        switch count {
        case 0: return L("app_rules.tile_exceptions.none", "None")
        case 1: return L("app_rules.tile_exceptions.one", "1 app")
        default:
            return L(
                "app_rules.tile_exceptions.many",
                "%1$d apps",
                count
            )
        }
    }

    static var title: String {
        L(
            "app_rules.auto_float",
            "Float fixed-size and menu-bar app windows"
        )
    }

    static var help: String {
        L(
            "app_rules.auto_float.help",
            "KiwiDesk’s guess is usually right. Where it is wrong for "
                + "an app, add the app to %1$@ below.\n\n"
                + "Turn it off and only your "
                + "Float rules float a window. Dialogs, sheets and "
                + "panels float either way.",
            L("app_rules.tile", "Tile instead")
        )
    }

    static func value(_ on: Bool) -> String {
        on
            ? L("app_rules.auto_float.on", "On")
            : L("app_rules.auto_float.off", "Off")
    }

    static var offNote: String {
        L(
            "app_rules.auto_float.off_note",
            "Off, so only Float rules float a window here. Tile rules "
                + "have nothing to change."
        )
    }

    static var tileTitle: String { L("app_rules.tile", "Tile instead") }

    static var tileHelp: String {
        L(
            "app_rules.tile.help",
            "A Tile rule tiles an app’s windows that would otherwise "
                + "float automatically. Dialogs, sheets and panels still "
                + "float, and a Float rule for the same app still floats "
                + "the windows it matches."
        )
    }

    static var tiles: String { L("app_rules.tile.tiles", "Tiles") }

    static var removeHelp: String {
        L("app_rules.tile.remove.help", "Remove this Tile rule")
    }

    static var inert: String {
        L(
            "app_rules.tile.inert",
            "⚠ Its Float rule already floats every window, so this "
                + "Tile rule has no effect."
        )
    }
}
