import SwiftUI

/// The header's fixed parts (#4152 ▸ Ruling 7): the ground, its
/// hairline and the one Simple | Advanced switch, none of which
/// moves when the root changes. The roots' title blocks stand on it.
struct SettingsShellHeader<Blocks: View>: View {
    @ObservedObject var model: SettingsModel
    let branch: ShellMotion.Branch
    @ViewBuilder let blocks: Blocks

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) { blocks }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(SettingsTheme.headerGround)
            SettingsTheme.hairline.frame(height: 1)
        }
        // The arriving block's height applies at once: the switch's
        // press animates what it changes. Below the switch, whose own
        // highlight glides on that press.
        .animation(nil, value: branch)
        .overlay(alignment: .topTrailing) { rootSwitch }
    }

    /// Every page is Advanced's, so it carries the switch too
    /// (#2737 ruling 1). After the blocks, so Tab and VoiceOver
    /// reach it last in the header on both roots.
    @ViewBuilder private var rootSwitch: some View {
        if SettingsRootSwitch.shows(model) {
            SettingsRootSwitch(model: model)
                .padding(.top, SettingsHeaderBar.topInset)
                .padding(.trailing, SettingsHeaderBar.gutter)
        }
    }
}
