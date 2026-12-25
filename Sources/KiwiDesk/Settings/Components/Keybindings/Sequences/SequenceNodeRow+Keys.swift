import KiwiDeskCore
import SwiftUI

/// The keys under a sequence or a branch (#4152 ▸ lane 5c): one step
/// in, a rail in that step, "Add Action" last. Past `indentCap` they
/// list flat under a caption naming the path (#3425).
extension SequenceNodeRow {
    /// What each level steps in by, and the gutter its folds stand in.
    static let step: CGFloat = 24
    /// A level's rail, centred in its step.
    static let railWidth: CGFloat = 1
    static var railInk: Color { SettingsTheme.ink.opacity(0.25) }

    /// The deepest level that still steps in: keys deeper list flat
    /// in its column.
    static let indentCap = 4

    private var keysFlat: Bool { path.count - 1 >= Self.indentCap }

    var keys: some View {
        HStack(alignment: .top, spacing: 0) {
            if !keysFlat {
                Color.clear
                    .frame(width: Self.step)
                    .overlay {
                        Self.railInk.frame(width: Self.railWidth)
                    }
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                if keysFlat { flatCaption }
                ForEach(node.steps ?? []) { step in
                    SequenceNodeRow(
                        model: model,
                        editing: editing,
                        node: step,
                        path: path + [step.combo],
                        tree: tree
                    )
                }
                addAction
            }
        }
        .background { if isLeader { escapeRoute } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    private var addAction: some View {
        Button {
            let key = SequenceTree.newEndKey()
            editing.edit {
                SequenceTree.appending(key, to: node.id, in: $0)
            }
            tree.fresh = key.id
        } label: {
            Label(
                L("shortcuts.sequence.add_action", "Add Action"),
                systemImage: "plus"
            )
        }
        .settingsActionButton()
        // Which level it adds to, where two stand close.
        .help(name)
    }

    /// A branch's fold, over the rail of the level it stands in: the
    /// card's fill breaks the line behind it.
    var fold: some View {
        Button {
            withAnimation(SettingsDisclosureMotion.open(reduceMotion)) {
                if isOpen {
                    model.nav.foldedBranches.insert(node.id)
                    model.closeFoldedWell(under: node)
                } else {
                    model.nav.foldedBranches.remove(node.id)
                }
            }
        } label: {
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .frame(width: Self.step, height: Self.step)
                // Taller than the line, or a first key's rail shows above.
                .background(SettingsTheme.card.frame(width: 14, height: 30))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(SettingsTheme.ink2)
        .accessibilityLabel(name)
        .accessibilityValue(SettingsDisclosureState.spoken(isOpen))
        .accessibilitySortPriority(1)
    }

    /// Escape closes the tree while no key's Lua is open, whose own
    /// Cancel takes it first. A button, since `.onExitCommand` needs
    /// focus a click leaves nowhere.
    @ViewBuilder private var escapeRoute: some View {
        if model.nav.luaWell == nil {
            Button(L("footer.cancel", "Cancel")) {
                _ = model.toggleShortcutRow(node.id, reduceMotion)
                if SettingsInputSource.movesFocus {
                    tree.focus.wrappedValue = .toggle(node.id)
                }
            }
            .keyboardShortcut(.cancelAction)
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    /// A flat branch's first line: the path shortened, read whole on
    /// hover and by VoiceOver (#3425).
    private var flatCaption: some View {
        Text(SequencePathWords.shortened(path))
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .help(SequencePathWords.spoken(path))
            .accessibilityLabel(SequencePathWords.spoken(path))
    }
}
