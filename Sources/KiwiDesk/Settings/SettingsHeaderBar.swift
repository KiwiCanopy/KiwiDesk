import KiwiDeskCore
import SwiftUI

/// The page header (#4152 ▸ Ruling 4): the page's title and its
/// live summary, the profile chip and the Simple | Advanced switch;
/// on Simple, Simple's own title row.
struct SettingsHeaderBar: View {
    @ObservedObject var model: SettingsModel

    private var destination: SettingsDestination {
        model.destination
    }

    private var showsProfileContext: Bool {
        model.showsSimple || destination.showsProfileContext
    }

    @ViewBuilder var body: some View {
        VStack(spacing: 0) {
            rows
                .zIndex(1)
            SettingsTheme.hairline.frame(height: 1)
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 6) {
            titleRow
            if showsProfileContext {
                if let name = model.editingProfile {
                    notLoadedRow(name)
                }
                if let status = statusText {
                    statusRow(status)
                }
            }
            // The Lua editor's Save refuses through it too (#2206),
            // and General opens that editor on a profileless page.
            if showsProfileContext || model.editingLua,
                let warning = model.profileWarning
            {
                warningRow(warning)
            }
            // Another Mac's change landed under unsaved edits (#2324).
            if let arrived = model.sync.arrived {
                arrivedRow(arrived)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SettingsTheme.headerGround)
    }

    @ViewBuilder private var titleRow: some View {
        if model.showsSimple {
            simpleTitleRow
        } else {
            advancedTitleRow
        }
    }

    private var advancedTitleRow: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(destination.title)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(SettingsTheme.ink)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                PageSummaryLine(model: model, destination: destination)
            }
            .layoutPriority(1)
            Spacer(minLength: 12)
            if destination.showsProfileContext {
                profileChip
            }
            // Every page is Advanced's, so it carries the switch too
            // (#2737 ruling 1); the Lua editor is neither root.
            if !model.editingLua {
                SettingsRootSwitch(model: model)
            }
        }
    }

    /// Profile edit target dropdown chip (#18, #1393), the whole
    /// chip its menu's hit area.
    private var profileChip: some View {
        ProfileEditTargetMenu(model: model)
    }
}
