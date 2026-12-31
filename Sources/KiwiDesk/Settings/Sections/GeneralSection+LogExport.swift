import KiwiDeskCore
import SwiftUI

/// General ▸ Files & Reset: the log export (#1209) — rung zero of the
/// recovery ladder, the first thing a user in trouble should do,
/// because it changes nothing. The action-row shape (#2439): the
/// range menu, then the button it feeds, under the text.
extension GeneralSection {
    @ViewBuilder var exportLogRows: some View {
        SettingsActionRow(
            title: L("general.advanced.log.row", "Log"),
            caption: L(
                "general.advanced.log.export.caption",
                "The log for that time range, to attach to a "
                    + "bug report. Changes nothing."
            ),
            help: L(
                "general.advanced.log.export.help",
                "If you can make the problem happen again, "
                    + "do that first, then export — the range "
                    + "counts back from now. The file holds "
                    + "the settings you changed and what "
                    + "KiwiDesk itself wrote to the macOS log; "
                    + "it can name your apps, windows, Spaces, "
                    + "profiles and folders, and show other "
                    + "personal details, so glance through it "
                    + "before attaching."
            ),
            helpSubject: SettingsCatalog.general.generalAdvanced
                .children.exportLog.text,
            stacks: true
        ) {
            HStack(spacing: 6) {
                // Named for VoiceOver by the range key: nothing
                // visible names the menu, the button names the
                // export.
                Picker("", selection: $logRange) {
                    ForEach(SettingsModel.LogExportRange.allCases) {
                        Text($0.title).tag($0)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .neutralMenuLabel()
                .fixedSize()
                .accessibilityLabel(
                    L("general.advanced.log.range", "Time range")
                )
                .accessibilityValue(logRange.title)
                .searchAnchored(
                    SettingsCatalog.general.generalAdvanced
                        .children.logRange
                )
                Button(advancedExportLabel) {
                    let choice = logRange
                    Task { await model.exportLog(choice) }
                }
                .settingsActionButton()
                .accessibilityLabel(
                    SettingsCatalog.general.generalAdvanced
                        .children.exportLog.text
                )
                // Always drawn, faded when idle (gui-conventions.md ▸ grey,
                // don't hide), and last: the row stacks, so a leading one
                // would indent it.
                ProgressView()
                    .controlSize(.small)
                    .opacity(model.isExportingLog ? 1 : 0)
                    .accessibilityHidden(!model.isExportingLog)
            }
            // A row too wide widens the page, which
            // `ListPagesFitTests` sees; a squeezed button it does not.
            .fixedSize()
        }
        .searchAnchored(
            SettingsCatalog.general.generalAdvanced.children
                .exportLog
        )
    }

    /// The short label both export buttons wear; each names its
    /// export for VoiceOver.
    var advancedExportLabel: String {
        L("general.advanced.action.export", "Export…")
    }

    /// The problem alert — built from the problem it narrates
    /// (#843's `presenting:` shape), cleared on dismiss.
    var logExportProblemBinding: Binding<Bool> {
        Binding(
            get: { model.logExportProblem != nil },
            set: { if !$0 { model.logExportProblem = nil } }
        )
    }
}
