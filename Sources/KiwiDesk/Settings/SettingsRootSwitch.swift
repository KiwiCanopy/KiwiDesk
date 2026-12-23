import KiwiDeskCore
import SwiftUI

/// The `Simple | Advanced` segment at the header's trailing edge
/// (#2737): the same control in the same place on both roots. Its
/// label says which root shows; no hue marks the mode. A tap on
/// the selected segment must still reach `pickRoot`: after a
/// landing it is how Advanced is stored (`SegmentedPicker.select`
/// does not skip the selected value). The shell's header draws the
/// one there is, so it stays put while the roots change under it
/// (#4152 ▸ Ruling 7); a title block draws its `Room`.
struct SettingsRootSwitch: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        SegmentedPicker(
            spokenLabel: L("settings.root.ax", "Settings to show"),
            selection: Binding(
                get: { model.settingsRoot },
                set: { model.pickRoot($0) }
            ),
            options: [
                (Self.simpleTitle, SettingsRoot.simple),
                (Self.advancedTitle, SettingsRoot.advanced),
            ],
            // No hue marks the mode (#2737 ruling 1).
            neutral: true
        )
        .fixedSize()
    }

    /// Whether the header draws it: the Lua editor is neither root.
    static func shows(_ model: SettingsModel) -> Bool { !model.editingLua }

    /// The switch's size as empty room: no pointer, focus or
    /// VoiceOver.
    struct Room: View {
        let model: SettingsModel

        var body: some View {
            SettingsRootSwitch(model: model).disabled(true).hidden()
        }
    }

    @MainActor static var simpleTitle: String {
        L("settings.root.simple", "Simple")
    }

    /// Also the link title of every "kept in Advanced" sentence.
    @MainActor static var advancedTitle: String {
        L("settings.root.advanced", "Advanced")
    }
}
