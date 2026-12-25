import KiwiDeskCore
import SwiftUI

/// Focus ▸ Space history (#1655): a group headed like the per-Space
/// families, whose first row names the current behaviour in a
/// menu — two peers, neither an "off" — in the shared setting
/// row's shape (#2670); the two
/// history shortcuts follow it. Greyed with its reason on a stored
/// profile saved for one screen, where both choices walk the same
/// history.
struct SpaceHistoryRow: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(SpaceHistoryWords.title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
            ShortcutSettingRow(
                title: SpaceHistoryWords.kept,
                help: SpaceHistoryWords.help,
                helpSubject: SpaceHistoryWords.title,
                reach: { reach },
                control: { menu }
            )
            if oneScreen {
                Text(reason)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .padding(.leading, SettingsMetrics.shortcutTextIndent)
            }
        }
    }

    private var menu: some View {
        Picker(
            SpaceHistoryWords.title,
            selection: $model.config.spaceHistory
        ) {
            ForEach(SpaceHistoryKind.allCases, id: \.self) {
                Text(SpaceHistoryWords.value($0)).tag($0)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .neutralMenuLabel()
        .controlSize(.regular)
        .fixedSize()
        .accessibilityLabel(SpaceHistoryWords.title)
        .accessibilityValue(
            SpaceHistoryWords.value(model.config.spaceHistory)
        )
        .modifier(GreyOut(active: oneScreen, help: reason))
    }

    private var oneScreen: Bool { model.spaceHistoryRunsOnOneScreen }

    private var reason: String {
        L(
            "shortcuts.space_history.one_screen",
            "This profile runs on one screen, where both work the "
                + "same."
        )
    }

    @ViewBuilder private var reach: some View {
        if model.offersReachColumn, let reading = model.historyReach() {
            RuleReachControl(
                model: model,
                family: .history,
                app: RuleReachTable<SpaceHistoryKind>.spaceHistoryKey,
                subject: SpaceHistoryWords.title,
                reading: reading,
                value: SpaceHistoryWords.value(model.config.spaceHistory),
                compact: true
            )
        }
    }
}

extension SettingsModel {
    /// The Space history row greys (#1655): the edited stored
    /// profile runs on one screen. The live page edits what every
    /// profile shares, so it never greys.
    var spaceHistoryRunsOnOneScreen: Bool {
        guard let name = editingProfile,
            let summary = profiles.summaries.first(where: { $0.name == name })
        else { return false }
        return !summary.counts.contains {
            SpaceHistoryKind.choiceMatters(screens: $0)
        }
    }
}

/// What the Space history row is called and how its value reads —
/// one home for the row, the diff pill and the checklist.
@MainActor
enum SpaceHistoryWords {
    static var title: String {
        L("shortcuts.space_history", "Space history")
    }

    /// The setting row's label, under the group's heading.
    static var kept: String {
        L("shortcuts.space_history.kept", "History kept")
    }

    static var help: String {
        L(
            "shortcuts.space_history.choice_help",
            "%1$@: each screen remembers its own Spaces, and going "
                + "back or forward changes the Space on the screen you "
                + "are working on. %2$@: one history across every "
                + "screen, so going back may take you to another "
                + "screen. With one screen, both work the same.",
            value(.perScreen),
            value(.allScreens)
        )
    }

    static func value(_ kind: SpaceHistoryKind) -> String {
        switch kind {
        case .perScreen:
            L("shortcuts.space_history.per_screen", "Per screen")
        case .allScreens:
            L("shortcuts.space_history.all_screens", "All screens")
        }
    }
}
