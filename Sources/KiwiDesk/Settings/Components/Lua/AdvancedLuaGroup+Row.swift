import KiwiDeskCore
import SwiftUI

/// One Lua binding's line (#4152): icon, Description, the Lua button,
/// the first line of its Lua, reach, keys and remove; its well opens
/// under it. VoiceOver reads the row as one binding named as KiwiHub
/// names it.
extension AdvancedLuaGroup {
    /// What a title keeps: beside its Lua, and alone in a card too
    /// narrow for both.
    static let titleMinWidths: (beside: CGFloat, alone: CGFloat) = (120, 60)

    func row(_ binding: Binding<KeyBinding>) -> some View {
        let value = binding.wrappedValue
        let name = Self.rowName(value)
        let offHint = model.luaRowSideOffHint(value)
        return VStack(alignment: .leading, spacing: 6) {
            line(binding, name: name, unavailable: offHint)
                .id(ShortcutRowLine.target(value.id))
                .readsRowPlace {
                    model.shortcutsPage.rowPlaces[value.id] = $0
                }
            if offHint != nil { KiwiHubSideOffNote(model: model) }
            deadWarning(value)
            if model.nav.luaWell?.id == value.id {
                LuaWell(model: model, binding: value, name: name) {
                    closed(value.id, $0)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
        .id(value.id.uuidString)
        .onAppear { judge(value.id) }
    }

    private func line(
        _ binding: Binding<KeyBinding>,
        name: String,
        unavailable: String?
    ) -> some View {
        ShortcutKeyRow(
            textIndent: SettingsMetrics.iconButtonTextIndent,
            unavailable: unavailable
        ) {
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
            LuaEditButton(
                isOpen: model.nav.luaWell?.id == binding.wrappedValue.id,
                name: name
            ) { toggleWell(binding.wrappedValue.id) }
            .focused($focusedCode, equals: binding.wrappedValue.id)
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

    /// The name KiwiHub lists the row under: its description, else
    /// its Lua; a row with neither is a new binding.
    static func rowName(_ binding: KeyBinding) -> String {
        if !binding.desc.trimmed.isEmpty { return binding.desc }
        if !binding.lua.isEmpty { return LuaBodyShape.firstLine(binding.lua) }
        return L("shortcuts.lua.new_binding", "New binding")
    }

    private func descPlaceholder(_ binding: KeyBinding) -> String {
        binding.lua.isEmpty
            ? L("shortcuts.lua.desc_placeholder", "Description")
            : LuaBodyShape.firstLine(binding.lua)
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
            reading: model.conflictReading(
                for: binding.wrappedValue,
                in: bindings,
                system: systemShortcutState
            ),
            narrowing: model.sideNarrowing(
                for: binding.wrappedValue,
                in: bindings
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
                    release: model.releaseKey,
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
            sharedFrom: { model.keyRemovalReach(binding.wrappedValue) },
            onClear: {
                model.recordKeyClear(binding.wrappedValue.id, $0)
                binding.wrappedValue.combo = ""
            }
        )
    }
}
