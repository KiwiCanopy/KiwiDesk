import KiwiDeskCore
import SwiftUI

/// What the Key sequences card hands every line of its trees.
struct SequenceTreeContext {
    let catalog: SequenceActionCatalog
    /// The branches folded by hand; every one starts open.
    @Binding var collapsed: Set<UUID>
    /// The node just added, whose recorder arms on arrival.
    @Binding var fresh: UUID?
    let focus: FocusState<SequenceFocus?>.Binding
    /// Whether the card has room for "Keys: 4", or for the 4 alone.
    let wideCount: Bool
    /// Asks the page to keep a line in place as something opens.
    let onScroll: (LuaWellScroll) -> Void
}

/// Where a key sequence's focus goes back to after a click took its
/// control away.
enum SequenceFocus: Hashable {
    case toggle(UUID)
    case lua(UUID)
    case remove(UUID)
}

/// One node of a key sequence (#1871 ▸ Settings; #4152 ▸ lane 5c):
/// the sequence's own row, whose keys open under it, or one of those
/// keys — its recorder first, then what it does, then its remove. A
/// key that opens more keys wears its icon and name, its fold in the
/// gutter before its recorder, so a level's recorders start at one x.
struct SequenceNodeRow: View {
    @ObservedObject var model: SettingsModel
    let editing: SequenceEditing
    let node: KeyBinding
    /// The stored chords from the leader down to this node.
    let path: [String]
    let tree: SequenceTreeContext
    @Environment(\.systemShortcutState)
    var systemShortcutState
    @Environment(\.keybindingLayerName) var layerName
    @Environment(\.kiwiDeskReduceMotion) var reduceMotion
    @State private var confirmingDelete = false
    @State var picking: SequencePickRequest?
    @State var verdict: LuaVerdict?
    /// "App…" swapped the app list in for the action picker.
    @State var choosingApp = false
    /// "Shortcut…" swapped the Shortcuts list in likewise (#3526).
    @State var choosingShortcut = false

    var isLeader: Bool { node.id == editing.rootID }
    var isOpen: Bool {
        isLeader
            ? model.nav.openRow?.id == node.id
            : !tree.collapsed.contains(node.id)
    }
    var name: String {
        SequenceNames.name(
            of: node,
            catalog: tree.catalog,
            config: model.config
        )
    }
    /// Where the lines under this one start: under its title, or
    /// under a key's recorder.
    private var textIndent: CGFloat {
        isLeader ? SettingsMetrics.iconButtonTextIndent : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ShortcutKeyRow(spacing: 8, textIndent: textIndent) {
                if isLeader { leaderLine } else { keyLine }
            }
            .id(ShortcutRowLine.target(node.id))
            .readsLuaPlace { model.shortcutsPage.luaPlaces[node.id] = $0 }
            if node.isSequence, node.steps?.isEmpty ?? true {
                Text(L("shortcuts.sequence.empty", "Does nothing yet"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, textIndent)
            }
            luaPart
            if node.isSequence, isOpen { keys }
        }
        .id(node.id.uuidString)
        .onAppear { judge() }
        // Judged once committed, never per keystroke (#2574).
        .onChange(of: model.nav.luaWell) { was, _ in
            if was?.id == node.id { judge() }
        }
        // A well armed once: rebuilt later, it waits for a click.
        .onDisappear { if tree.fresh == node.id { tree.fresh = nil } }
        .confirmationDialog(
            L(
                "shortcuts.sequence.delete_title",
                "Remove \u{201C}%1$@\u{201D} and every key under it?",
                name
            ),
            isPresented: $confirmingDelete
        ) {
            Button(
                L("shortcuts.sequence.delete_confirm", "Remove"),
                role: .destructive
            ) { remove() }
        }
    }

    // MARK: - Lines

    /// The sequence as a Personal row: icon, name, its keys' toggle,
    /// then reach, recorder and trash as every shortcut row's.
    @ViewBuilder private var leaderLine: some View {
        branchFace
        SequenceKeysToggle(
            count: SequenceTree.keyCount(node),
            wide: tree.wideCount,
            isOpen: isOpen,
            name: name,
            action: toggle
        )
        .focused(tree.focus, equals: .toggle(node.id))
        KeyReachColumn(model: model, layer: layerName, binding: node)
        recorder
        KeyReachTrash(
            model: model,
            layer: layerName,
            binding: node
        ) { requestDelete() }
    }

    @ViewBuilder private var keyLine: some View {
        recorder.fixedSize().layoutPriority(1)
            .overlay(
                alignment: Alignment(
                    horizontal: .leading,
                    vertical: .shortcutLine
                )
            ) {
                if node.isSequence { fold.offset(x: -Self.step) }
            }
        if node.isSequence {
            branchFace
        } else {
            action
            if node.kind == .custom { luaButton }
            Spacer(minLength: 0)
        }
        AppRuleDeleteButton(
            help: L("shortcuts.sequence.remove", "Remove key"),
            sharedFrom: nil
        ) { _ in requestDelete() }
        .focused(tree.focus, equals: .remove(node.id))
    }

    /// A sequence's or a branch's icon and name, edited in place.
    @ViewBuilder private var branchFace: some View {
        ShortcutSymbolPicker.branch(
            editing.field(node.id, \.symbol),
            name: name
        )
        TextField(
            L("shortcuts.sequence.name", "Name"),
            text: editing.field(node.id, \.label)
        )
        .textFieldStyle(.roundedBorder)
        // The one part that gives way (#3425).
        .frame(minWidth: Self.nameMinWidth, maxWidth: .infinity)
        .accessibilityLabel(nameLabel)
    }

    /// What a name keeps in the narrowest card, both marks drawn.
    static let nameMinWidth: CGFloat = 60

    // MARK: - Edits

    /// Opens or folds the sequence's keys.
    private func toggle() {
        if let scroll = model.toggleShortcutRow(node.id, reduceMotion) {
            tree.onScroll(scroll)
        }
    }

    /// Rewrites this key's action; a Lua well over it goes with it.
    func rewrite(_ change: (inout KeyBinding) -> Void) {
        editing.update(node.id, change)
        model.closeStaleRow()
    }

    private func requestDelete() {
        if node.isSequence, !(node.steps?.isEmpty ?? true) {
            confirmingDelete = true
        } else {
            remove()
        }
    }

    private func remove() {
        let siblings =
            editing.root
            .flatMap { SequenceTree.parent(of: node.id, in: $0) }?
            .steps?.map(\.id) ?? []
        let next = DeletionFocus.neighbour(after: node.id, in: siblings)
        editing.remove(node.id)
        model.closeStaleRow()
        if SettingsInputSource.movesFocus, let next {
            tree.focus.wrappedValue = .remove(next)
        }
    }
}
