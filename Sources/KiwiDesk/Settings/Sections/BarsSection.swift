import KiwiDeskCore
import SwiftUI

/// Profile Bars settings section: what the bars and the Pocket share,
/// the Pocket, each one's own place, then each bar's look (#293,
/// #678, #1517, #4152 ▸ lane 6). No colours
/// here: a colour renders in ONE area — Colors & glass — which
/// `SettingsColorSurfaceTests` pins.
struct BarsSection: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        ScrollView {
            SettingsPageColumn {
                SharedLookPointer(model: model)
                KiwiShelfCard(model: model)
                PocketCard(model: model)
                EachBarCard(model: model)
                SpaceBarCard(model: model)
                AppBarCard(model: model)
            }
        }
    }
}
