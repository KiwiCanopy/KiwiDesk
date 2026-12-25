import KiwiDeskCore
import SwiftUI

/// A Lua binding's editor, open under its row (#4152): the shortcut
/// group, the body, then Cancel and Done. Every field writes the draft
/// as it is typed. A sequence key's line has no room for its icon and
/// title, so they lead here.
struct LuaWell: View {
    @ObservedObject var model: SettingsModel
    let binding: KeyBinding
    let name: String
    /// Cancel or Done closed it, so the row can take focus back.
    let onClose: (Close) -> Void

    enum Close { case cancel, done }

    /// The body's height, held while it is empty or long.
    static let bodyHeight: CGFloat = 140
    /// The room the opened well needs under its row, the gap above it
    /// included.
    nonisolated static let room: CGFloat = 250
    /// What `face` adds to it.
    nonisolated static let faceRoom: CGFloat = 36

    var body: some View {
        DependentWell(greyed: false) {
            if model.nav.luaWell?.face != nil { face }
            HStack(spacing: 8) {
                Text(L("shortcuts.sequence.group", "Shortcut group"))
                    .foregroundStyle(SettingsTheme.ink2)
                    .accessibilityHidden(true)
                ShortcutGroupField(
                    group: field(\.group),
                    inUse: { model.shortcutGroupsInUse() },
                    rowName: name,
                    onEscape: cancel
                )
            }
            LuaBodyBox(
                text: field(\.lua),
                spokenName: L("shortcuts.lua.body_ax", "Lua for %1$@", name),
                placeholder: L(
                    "shortcuts.lua_placeholder",
                    "Lua, e.g. KiwiDesk.reload_config()"
                ),
                takesFocus: model.shortcutsPage.wellFocus == binding.id
            )
            .frame(height: Self.bodyHeight)
            // One opening, one caret: a row scrolled back takes none.
            .onAppear { model.shortcutsPage.wellFocus = nil }
            HStack {
                LuaActionsLink()
                Spacer()
                Button(L("footer.cancel", "Cancel"), action: cancel)
                    .settingsActionButton()
                    .keyboardShortcut(.cancelAction)
                Button(L("common.done", "Done")) {
                    model.closeLuaWell()
                    onClose(.done)
                }
                .kiwiProminentButton()
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
    }

    private var face: some View {
        HStack(spacing: 8) {
            ShortcutSymbolPicker.lua(field(\.symbol), name: name)
            TextField(
                L("shortcuts.lua.desc_placeholder", "Description"),
                text: field(\.desc)
            )
            .textFieldStyle(.roundedBorder)
            .accessibilityLabel(
                L("shortcuts.lua.desc_ax", "Description for %1$@", name)
            )
        }
    }

    private func cancel() {
        model.cancelLuaWell()
        onClose(.cancel)
    }

    private func field(
        _ path: WritableKeyPath<KeyBinding, String>
    ) -> Binding<String> {
        Binding(
            get: { binding[keyPath: path] },
            set: { model.writeLuaWell(path, $0, of: binding.id) }
        )
    }
}
