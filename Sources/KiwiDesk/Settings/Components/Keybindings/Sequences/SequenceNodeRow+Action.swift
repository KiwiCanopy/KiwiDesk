import KiwiDeskCore
import SwiftUI

/// What an end key does: the one action pop-up, or the app or
/// Shortcuts list it swapped in, and a Lua key's editor.
extension SequenceNodeRow {
    @ViewBuilder var action: some View {
        if choosingApp {
            AppPickerButton(
                placeholder: L("shortcuts.choose_app", "Choose app…"),
                selection: AppleShortcutAction.isAppRow(node) ? name : nil,
                onPick: pickApp,
                escapeLabel: L("shortcuts.other_ellipsis", "Other…"),
                onEscape: {
                    if let app = AppBundlePanel.pick() { pickApp(app) }
                },
                opensOnAppear: true,
                onClose: { choosingApp = false }
            )
            .fixedSize()
            .accessibilityLabel(actionLabel)
        } else if choosingShortcut {
            AppleShortcutPickerButton(
                core: model.core,
                selection: AppleShortcutAction.name(from: node.lua),
                onPick: { name in
                    rewrite { $0 = SequenceTree.shortcutKey($0, name: name) }
                },
                opensOnAppear: true,
                onClose: { choosingShortcut = false }
            )
            .fixedSize()
            .accessibilityLabel(actionLabel)
        } else {
            actionMenu
                .focused(tree.focus, equals: .action(node.id))
        }
    }

    private var actionMenu: some View {
        SequenceActionMenu(
            face: SequencePickFace(node),
            catalog: tree.catalog,
            spokenLabel: actionLabel,
            pins: [
                SequencePickPin(
                    id: "branch",
                    title: SequenceActionMenu.branchLabel,
                    symbol: "plus"
                ) { extend() }
            ],
            marksKind: true,
            onPick: { command in
                rewrite { $0 = SequenceTree.endKey($0, running: command) }
            },
            onApp: { choosingApp = true },
            onShortcut: { choosingShortcut = true },
            onLua: {
                // Opened first, so Cancel brings back the action the
                // key had.
                if model.nav.luaWell?.id != node.id { toggleLua() }
                editing.update(node.id) { $0 = SequenceTree.luaKey($0) }
            },
            request: $picking
        )
    }

    /// A named branch and an armed key under it (#1871).
    private func extend() {
        let key = SequenceTree.newEndKey()
        rewrite {
            $0 = SequenceTree.branch($0)
            $0.steps = [key]
        }
        model.nav.foldedBranches.remove(node.id)
        tree.fresh = key.id
    }

    private func pickApp(_ app: InstalledApps.App) {
        rewrite {
            $0 = SequenceTree.appKey(
                $0,
                bundleID: app.bundleID,
                name: app.name
            )
        }
    }

    // MARK: - Lua

    var luaButton: some View {
        LuaEditButton(
            isOpen: model.nav.luaWell?.id == node.id,
            name: name,
            action: toggleLua
        )
        .focused(tree.focus, equals: .lua(node.id))
    }

    private func toggleLua() {
        if let scroll = model.toggleShortcutRow(node.id, reduceMotion) {
            tree.onScroll(scroll)
        }
    }

    /// Under a Lua key: what is wrong with its Lua, then its editor.
    @ViewBuilder var luaPart: some View {
        if node.kind == .custom {
            if let problem = verdict?.problem(of: node.lua) {
                LuaDeadWarning(problem: problem)
            }
            if model.nav.luaWell?.id == node.id {
                LuaWell(model: model, binding: node, name: name) {
                    closed($0)
                }
            }
        }
    }

    /// Asks Core about a Lua key's committed Lua (#2574).
    func judge() {
        guard let key = editing.stored(node.id), key.kind == .custom
        else { return }
        verdict = LuaVerdict(
            lua: key.lua,
            problem: model.core.shortcutLuaProblem(key.lua)
        )
    }

    private func closed(_ how: LuaWell.Close) {
        if SettingsInputSource.movesFocus {
            // Cancel may have brought back an action without Lua.
            let isLua = editing.stored(node.id)?.kind == .custom
            tree.focus.wrappedValue = isLua ? .lua(node.id) : .action(node.id)
        }
        guard how == .done, let lua = editing.stored(node.id)?.lua,
            let problem = model.core.shortcutLuaProblem(lua)
        else { return }
        _ = DelayedAnnouncement.schedule(LuaDeadWarning.text(problem))
    }
}
