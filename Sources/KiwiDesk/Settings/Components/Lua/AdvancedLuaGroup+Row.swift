import KiwiDeskCore
import SwiftUI

/// One Lua binding's line (#4152): icon, Description, the Lua button,
/// the first line of its Lua, reach, keys and remove; its well opens
/// under it. VoiceOver reads the row as one binding named as KiwiHub
/// names it.
extension AdvancedLuaGroup {
    /// The card's width from which its rows have room to show their
    /// Lua beside the title, both marks drawn.
    nonisolated static let luaLineMinWidth: CGFloat = 540
    /// What a title keeps: beside its Lua, and alone in a card too
    /// narrow for both.
    static let titleMinWidths: (beside: CGFloat, alone: CGFloat) = (120, 60)

    func row(_ binding: Binding<KeyBinding>) -> some View {
        let value = binding.wrappedValue
        let name = Self.rowName(value)
        return VStack(alignment: .leading, spacing: 6) {
            line(binding, name: name)
                .id(Self.lineID(value.id))
                .readsLuaPlace {
                    model.shortcutsPage.luaPlaces[value.id] = $0
                }
            deadWarning(value)
            if model.nav.luaWell?.id == value.id {
                LuaWell(
                    model: model,
                    binding: value,
                    name: name,
                    placeholder: luaPlaceholder
                ) { closed(value.id, $0) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
        .id(value.id.uuidString)
        .onAppear { judge(value.id) }
    }

    private func line(
        _ binding: Binding<KeyBinding>,
        name: String
    ) -> some View {
        ShortcutKeyRow(textIndent: SettingsMetrics.iconButtonTextIndent) {
            ShortcutSymbolPicker.lua(binding.symbol, name: name)
            TextField(
                descPlaceholder(binding.wrappedValue),
                text: binding.desc
            )
            .textFieldStyle(.roundedBorder)
            .frame(
                minWidth: showsLuaLine
                    ? Self.titleMinWidths.beside : Self.titleMinWidths.alone,
                maxWidth: .infinity
            )
            .accessibilityLabel(
                L("shortcuts.lua.desc_ax", "Description for %1$@", name)
            )
            codeButton(id: binding.wrappedValue.id, name: name)
            if showsLuaLine { luaLine(binding.wrappedValue) }
            KeyReachColumn(
                model: model,
                layer: layerName,
                binding: binding.wrappedValue
            )
            recorder(binding, name: name)
            KeyReachTrash(
                model: model,
                layer: layerName,
                binding: binding.wrappedValue
            ) { remove(binding.wrappedValue.id) }
        }
    }

    /// The scroll target of a row's line, which keeps its height as
    /// the well opens; the row's own id spans the well too.
    static func lineID(_ id: UUID) -> String { "lua.line.\(id.uuidString)" }

    /// The name KiwiHub lists the row under: its description, else
    /// its Lua; a row with neither is a new binding.
    static func rowName(_ binding: KeyBinding) -> String {
        if !binding.desc.trimmed.isEmpty { return binding.desc }
        if !binding.lua.isEmpty { return LuaBodyShape.firstLine(binding.lua) }
        return L("shortcuts.lua.new_binding", "New binding")
    }

    /// A popover editor's title: its description, else what the row
    /// is. Never the first Lua line, which the editor draws below it.
    static func editorTitle(_ binding: KeyBinding) -> String {
        if !binding.desc.trimmed.isEmpty { return binding.desc }
        if binding.lua.isEmpty {
            return L("shortcuts.lua.new_binding", "New binding")
        }
        return L("shortcuts.lua.editor_title", "Lua binding")
    }

    private func descPlaceholder(_ binding: KeyBinding) -> String {
        binding.lua.isEmpty
            ? L("shortcuts.lua.desc_placeholder", "Description")
            : LuaBodyShape.firstLine(binding.lua)
    }

    private var luaPlaceholder: String {
        L("shortcuts.lua_placeholder", "Lua, e.g. KiwiDesk.reload_config()")
    }

    /// Opens and closes the well; the accent fills it while the well
    /// is open. A word, since `</>` is the row's icon while it has
    /// none of its own, as in KiwiHub.
    private func codeButton(id: UUID, name: String) -> some View {
        let isOpen = model.nav.luaWell?.id == id
        let help = L("shortcuts.lua.edit_ax", "Edit Lua for %1$@", name)
        return Button {
            toggleWell(id)
        } label: {
            Text(L("shortcuts.lua.edit_button", "Lua"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(
                    isOpen ? SettingsTheme.accentInk : SettingsTheme.ink2
                )
                .padding(4)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isOpen ? SettingsTheme.accent : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .iconHoverChip(resting: true, padding: 0)
        .focused($focusedCode, equals: id)
        .help(help)
        .accessibilityLabel(help)
        .accessibilityValue(
            isOpen
                ? L("settings.disclosure.ax_expanded", "expanded")
                : L("settings.disclosure.ax_collapsed", "collapsed")
        )
    }

    /// The Lua's first line, a second way to open the well. A row
    /// without a Description already reads it as its title.
    private func luaLine(_ binding: KeyBinding) -> some View {
        Text(
            binding.desc.trimmed.isEmpty
                ? "" : LuaBodyShape.firstLine(binding.lua)
        )
        .font(.system(.callout, design: .monospaced))
        .foregroundStyle(SettingsTheme.ink3)
        .lineLimit(1)
        .truncationMode(.tail)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { toggleWell(binding.id) }
        .accessibilityHidden(true)
    }

    private func recorder(
        _ binding: Binding<KeyBinding>,
        name: String
    ) -> some View {
        KeyRecorderField(
            name: name,
            combo: binding.wrappedValue.combo,
            reading: ConflictText.reading(
                for: binding.wrappedValue,
                in: bindings,
                config: model.config,
                system: systemShortcutState,
                sides: model.appWide.modifierSides
            ),
            narrowing: SideNarrowing.of(
                binding.wrappedValue,
                in: bindings,
                config: model.config,
                sides: model.appWide.modifierSides
            ),
            preflight: { combo in
                RecorderPreflight.rejection(
                    combo: combo,
                    excluding: {
                        [id = binding.wrappedValue.id] in
                        $0.id == id
                    },
                    bindings: $bindings,
                    config: model.config,
                    // Id-based: Replace mutates the array (removing
                    // a navigation holder shifts indices) before
                    // committing — an element binding captured by
                    // the ForEach would write the wrong row (#68
                    // review M2).
                    commit: {
                        record($0, id: binding.wrappedValue.id)
                    }
                )
            },
            onRecord: { record($0, into: binding) },
            onClear: {
                binding.wrappedValue.combo = ""
            }
        )
    }
}
