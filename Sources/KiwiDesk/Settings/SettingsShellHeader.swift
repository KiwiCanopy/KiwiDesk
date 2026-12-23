import SwiftUI

/// The header's fixed parts (#4152 ▸ Ruling 7): the ground, its
/// hairline and the one Simple | Advanced switch, none of which
/// moves when the root changes. The roots' title blocks stand on it.
struct SettingsShellHeader<Blocks: View>: View {
    @ObservedObject var model: SettingsModel
    @ViewBuilder let blocks: Blocks

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) { blocks }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(SettingsTheme.headerGround)
                .overlay(alignment: .topTrailing) { rootSwitch }
            SettingsTheme.hairline.frame(height: 1)
        }
    }

    /// Every page is Advanced's, so it carries the switch too
    /// (#2737 ruling 1); the Lua editor is neither root.
    @ViewBuilder private var rootSwitch: some View {
        if !model.editingLua {
            SettingsRootSwitch(model: model)
                .padding(.top, SettingsHeaderBar.topInset)
                .padding(.trailing, SettingsHeaderBar.gutter)
        }
    }
}
