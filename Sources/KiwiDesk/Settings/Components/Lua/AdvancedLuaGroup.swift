import AppKit
import KiwiDeskCore
import SwiftUI

/// Custom arbitrary Lua keybinding management group (#68 §3.6.1).
/// Raw Lua stays monospaced on purpose: arbitrary Lua IS the
/// capability, not a serialization leak. A row is one line; its Lua
/// and shortcut group open under it, one row at a time (#4152).
struct AdvancedLuaGroup: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    /// Runs after Add binding appends its row, which is last.
    let onAdd: () -> Void
    /// Asks the page to keep a row's line in place as its well opens.
    let onScroll: (LuaWellScroll) -> Void
    @Environment(\.systemShortcutState)
    var systemShortcutState
    @Environment(\.keybindingLayerName)
    var layerName
    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion
    @State var verdicts: [UUID: LuaVerdict] = [:]
    @State var showsLuaLine = true
    @FocusState var focusedCode: UUID?
    @Environment(\.shortcutsFilter) private var filter

    static var addLabel: String {
        L("shortcuts.add_binding", "Add binding")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach($bindings) { $binding in
                if ShortcutsGates.isLuaBinding(binding),
                    filter.shows(binding.id.uuidString)
                {
                    row($binding)
                }
            }
            if filter.shows(ShortcutsFilterEntry.addLua) {
                Button {
                    let fresh = KeyBinding(kind: .custom)
                    bindings.append(fresh)
                    model.openLuaWell(fresh.id, isNew: true)
                    onAdd()
                } label: {
                    Label(Self.addLabel, systemImage: "plus")
                }
                .settingsActionButton()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Once for the card, so every row drops its Lua together.
        .onGeometryChange(for: Bool.self) {
            $0.size.width >= Self.luaLineMinWidth
        } action: {
            showsLuaLine = $0
        }
        // An edit is judged once committed, never per keystroke
        // (#2574 ▸ Ruling): its well closing, or a Save moving what
        // Cancel goes back to.
        .onChange(of: model.nav.luaWell) { was, _ in
            if let was { judge(was.id) }
        }
    }

    /// Opens or closes a row's well, closing any other, and holds the
    /// clicked line where it is.
    func toggleWell(_ id: UUID) {
        let open = model.nav.luaWell?.id
        let scroll = model.shortcutsPage.luaPlaces[id]?
            .anchor(swapping: open != nil)
        withAnimation(SettingsDisclosureMotion.open(reduceMotion)) {
            if open == id {
                model.closeLuaWell()
            } else {
                model.openLuaWell(id)
            }
        }
        guard open != id, let scroll else { return }
        onScroll(LuaWellScroll(line: Self.lineID(id), anchor: scroll))
    }

    /// After Done or Cancel: the caret goes back to the row where the
    /// platform would have moved it (#991), and Done speaks a dead row.
    /// After a click nothing keeps focus: the clicked button goes with
    /// the field that had the caret, and the page would take it, whose
    /// own refusal sees no change (`ClickBornFocus`).
    func closed(_ id: UUID, _ how: LuaWell.Close) {
        if SettingsInputSource.movesFocus {
            focusedCode = id
        } else {
            NSApp?.keyWindow?.makeFirstResponder(nil)
        }
        guard how == .done, let row = bindings.first(where: { $0.id == id }),
            let problem = model.core.shortcutLuaProblem(row.lua)
        else { return }
        _ = DelayedAnnouncement.schedule(Self.deadText(problem))
    }

    func record(
        _ combo: String,
        into binding: Binding<KeyBinding>
    ) {
        binding.wrappedValue.combo = combo
        let id = binding.wrappedValue.id
        if let index = bindings.firstIndex(
            where: { $0.id == id }
        ) {
            model.noteRecordedCombo(
                bindings[index],
                in: bindings
            )
        }
    }

    /// Looks the row up by id at write time — safe after any
    /// structural mutation of the bindings array.
    func record(
        _ combo: String,
        id: UUID
    ) {
        guard
            let index = bindings.firstIndex(where: {
                $0.id == id
            })
        else { return }
        bindings[index].combo = combo
        model.noteRecordedCombo(
            bindings[index],
            in: bindings
        )
    }

    /// Removes the row from the draft.
    func remove(_ id: UUID) {
        if model.nav.luaWell?.id == id { model.nav.luaWell = nil }
        bindings.removeAll { $0.id == id }
    }
}
