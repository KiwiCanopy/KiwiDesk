import KiwiDeskCore
import SwiftUI

/// One root's title block (#4152 ▸ Ruling 4): the page's title, its
/// live summary and the profile chip, or Simple's own title row,
/// above the status lines. `SettingsShellHeader` draws the ground
/// and the switch; a block keeps the switch's room.
struct SettingsHeaderBar: View {
    @ObservedObject var model: SettingsModel
    /// The root this block titles: handed in, never read from the
    /// model, so a leaving block keeps its own title.
    let root: ShellMotion.Branch

    var destination: SettingsDestination {
        model.destination
    }

    private var showsProfileContext: Bool {
        root == .simple || destination.showsProfileContext
    }

    var body: some View {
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
        .padding(.horizontal, Self.gutter)
        .padding(.top, Self.topInset)
        .padding(.bottom, 18)
        .frame(
            maxWidth: .infinity,
            minHeight: Self.minHeight,
            alignment: .topLeading
        )
    }

    @ViewBuilder private var titleRow: some View {
        switch root {
        case .simple: simpleTitleRow
        case .advanced: advancedTitleRow
        }
    }
}
