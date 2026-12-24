import KiwiDeskCore
import SwiftUI

/// Profile Looks & Animations settings section (#678 Phase 3,
/// #1684), in Ruling 13's order (#4152): Look, Colors & glass with
/// the palettes and every colour in its drawers, Animations, and the
/// app-wide Space switch.
struct LooksSection: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        ScrollView {
            SettingsPageColumn {
                LooksShelf(model: model)
                ColorsAndGlassSection(model: model)
                MotionCard(model: model)
                // Live cards last on a profile's page (#3218).
                SpaceSwitchCard(model: model)
            }
        }
    }
}
