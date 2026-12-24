import KiwiDeskCore
import SwiftUI

/// A Lua body in its bordered box, the placeholder drawn while it is
/// empty and never written (#2688).
struct LuaBodyBox: View {
    @Binding var text: String
    /// What VoiceOver calls the body.
    let spokenName: String
    let placeholder: String
    var takesFocus = true

    /// The text's room inside the bordered box (#2688).
    static var textInset: NSSize { NSSize(width: 6, height: 6) }

    var body: some View {
        LuaSourceEditor(
            text: $text,
            spokenName: spokenName,
            placeholder: placeholder,
            takesFocus: takesFocus,
            inset: Self.textInset
        )
        .overlay(alignment: .topLeading) { placeholderText }
        // The container's edge, so the box reads as one (#2688).
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    SettingsTheme.hairline,
                    lineWidth: SettingsTheme.containerStroke
                )
        )
    }

    @ViewBuilder private var placeholderText: some View {
        if text.isEmpty {
            Text(placeholder)
                .font(
                    .system(
                        size: LuaSourceEditor.fontSize,
                        design: .monospaced
                    )
                )
                .foregroundStyle(SettingsTheme.ink3)
                .padding(
                    .leading,
                    Self.textInset.width + LuaSourceEditor.linePadding
                )
                .padding(.top, Self.textInset.height)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The actions page, one click from the body (#2688).
struct LuaActionsLink: View {
    var body: some View {
        Button(action: ActionsListLink.open) {
            Text(L("shortcuts.lua.actions_short", "Actions list"))
                .underline()
        }
        .buttonStyle(.plain)
        .font(.caption)
        .foregroundStyle(SettingsTheme.ink2)
        .linkHover()
    }
}
