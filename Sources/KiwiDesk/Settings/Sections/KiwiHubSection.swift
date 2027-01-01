import KiwiDeskCore
import SwiftUI

/// The KiwiHub page (#4166): which sides it has and their order,
/// what the Spaces side shows (#4460), the Space overview (#4528),
/// then the clipboard history's settings (#4167).
struct KiwiHubSection: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        ScrollView {
            SettingsPageColumn {
                KiwiHubSidesCard(model: model)
                DesktopOverviewCard(model: model)
                SpaceOverviewCard(model: model)
                ClipboardHistoryCard(model: model)
            }
        }
        .onAppear { model.showClipboardPage() }
        .onDisappear { model.hideClipboardPage() }
        // One host for both cards' questions.
        .modifier(ClipboardQuestionDialog(model: model))
    }
}
