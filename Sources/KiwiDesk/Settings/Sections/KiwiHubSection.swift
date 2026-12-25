import KiwiDeskCore
import SwiftUI

/// The KiwiHub page (#4166): which sides it has, and their order.
struct KiwiHubSection: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        ScrollView {
            SettingsPageColumn {
                KiwiHubSidesCard(model: model)
            }
        }
    }
}
