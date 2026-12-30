import KiwiDeskCore
import SwiftUI

/// The KiwiHub page (#4166): which sides it has and their order,
/// what the Desktop overview shows (#4460), then the clipboard
/// history's settings (#4167).
struct KiwiHubSection: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        ScrollView {
            SettingsPageColumn {
                KiwiHubSidesCard(model: model)
                DesktopOverviewCard(model: model)
                ClipboardHistoryCard(model: model)
            }
        }
        .onAppear { model.showClipboardPage() }
        .onDisappear { model.hideClipboardPage() }
        // One host for both cards' questions.
        .modifier(ClipboardQuestionDialog(model: model))
    }
}
