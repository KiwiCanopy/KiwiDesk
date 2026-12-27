import KiwiDeskCore
import SwiftUI

/// Raw Lua configuration editor tab and adoption interface (#68 §3.12).
struct LuaEditorTab: View {
    @ObservedObject var model: SettingsModel
    @State private var confirmingAdopt = false

    private let adoptGreen = Color(
        red: 0.16,
        green: 0.45,
        blue: 0.24
    )

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            LuaSourceEditor(text: $model.luaSource)
        }
        .padding(16)
        .confirmationDialog(
            L(
                "lua_editor.adopt.title",
                "%1$@ this config into the visual editor?",
                L("lua_editor.adopt", "Adopt")
            ),
            isPresented: $confirmingAdopt,
            titleVisibility: .visible
        ) {
            Button(L("lua_editor.adopt", "Adopt")) {
                model.adoptIntoGui()
            }
            Button(L("footer.cancel", "Cancel"), role: .cancel) {}
        } message: {
            Text(adoptMessage)
        }
    }

    /// Adoption confirmation message reflecting dirty state.
    /// Adopt is an eighth discard path (#515 review): it reads the
    /// original from DISK, never `luaSource`, then reloads — an
    /// unsaved buffer is dropped, and it keeps its own dialog (one
    /// gesture, one prompt), so that dialog must say so itself.
    private var adoptMessage: String {
        guard model.isDirty else {
            return L(
                "lua_editor.adopt.message",
                "Your current init.lua is kept as a "
                    + "commented-out backup."
            )
        }
        return L(
            "lua_editor.adopt.message_dirty",
            "Your current init.lua is kept as a commented-out "
                + "backup — but %1$@ reads that file from disk, "
                + "so the edits you haven't saved are dropped.",
            L("lua_editor.adopt", "Adopt")
        )
    }

    @ViewBuilder private var header: some View {
        if model.forcedLuaEditor {
            HStack(spacing: 8) {
                Label {
                    Text(foreignCodeCaption)
                } icon: {
                    // The Lua mark, as KiwiHub's own rows wear it
                    // (#2544).
                    Image(systemName: LuaMark.symbol)
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                Spacer()
                adoptButton.fixedSize()
                HelpButton(explanation: adoptHelpBody)
            }
        } else {
            HStack {
                Text(
                    L(
                        "lua_editor.editing_directly",
                        "Editing init.lua directly."
                    )
                )
                .foregroundStyle(.secondary)
                Spacer()
                Button(
                    L(
                        "lua_editor.back_to_visual",
                        "Back to visual editor"
                    )
                ) {
                    model.discardingEdits(
                        message: L(
                            "discard.visual_editor.message",
                            "Leaving the raw editor reloads "
                                + "init.lua from disk, dropping "
                                + "the Lua you haven't saved."
                        ),
                        confirmLabel: L(
                            "discard.visual_editor.confirm",
                            "Discard & leave"
                        )
                    ) {
                        model.showLuaEditor = false
                        model.reload()
                    }
                }
                .settingsActionButton()
                .fixedSize()
            }
            .font(.callout)
        }
    }

    private var foreignCodeCaption: String {
        L(
            "lua_editor.foreign_code",
            "This init.lua contains hand-written "
                + "Lua, so the visual editor is "
                + "disabled to avoid overwriting "
                + "it."
        )
    }

    private var adoptButton: some View {
        Button {
            confirmingAdopt = true
        } label: {
            Label(
                L(
                    "lua_editor.adopt_into_visual",
                    "Adopt into Visual Editor…"
                ),
                systemImage: "wand.and.stars"
            )
        }
        .buttonStyle(.borderedProminent)
        .tint(adoptGreen)
    }

    /// Adoption help description interpolating shortcut pane title
    /// (#515, #818).
    private var adoptHelpBody: String {
        L(
            "lua_editor.adopt_help.body",
            "Your init.lua isn't deleted: it's kept as a "
                + "commented-out backup in the new file. "
                + "Gaps, layouts, rules, and "
                + "keybindings are imported; a "
                + "shortcut that can't be read back "
                + "stays in the backup — re-add it in "
                + "\u{201C}%1$@\u{201D}.",
            SettingsDestination.shortcuts.title
        )
    }
}

/// Monospaced text editor wrapped around NSTextView
/// (`gui-layout.md`, #812).
struct LuaSourceEditor: NSViewRepresentable {
    @Binding var text: String
    /// What VoiceOver calls the text.
    var spokenName = "init.lua"
    /// VoiceOver's placeholder while the text is empty.
    var placeholder: String?
    /// Whether the text view takes the caret once it is in a window.
    var takesFocus = false
    /// Room between the text and the editor's edge.
    var inset = NSSize.zero

    /// The text's point size, which a drawn placeholder matches.
    static let fontSize: CGFloat = 12
    /// The text container's own leading room, stated rather than
    /// AppKit's default so a placeholder can line up with it.
    static let linePadding: CGFloat = 5

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        guard let textView = scroll.documentView as? NSTextView
        else { return scroll }
        textView.delegate = context.coordinator
        context.coordinator.textView = textView
        textView.isRichText = false
        textView.allowsUndo = true
        textView.textContainerInset = inset
        textView.textContainer?.lineFragmentPadding = Self.linePadding
        textView.font = .monospacedSystemFont(
            ofSize: Self.fontSize,
            weight: .regular
        )
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.string = text
        // An AppKit view re-earns what SwiftUI gives free
        // (gui-layout.md, #812). The FILENAME verbatim, not a new noun:
        // a translatable third name for the config file is
        // Family C drift (localization audit 2026-08-24).
        textView.setAccessibilityLabel(spokenName)
        textView.setAccessibilityPlaceholderValue(placeholder)
        if takesFocus {
            // Not in a window until the popover has been shown.
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
            }
        }
        return scroll
    }

    func updateNSView(
        _ scroll: NSScrollView,
        context: Context
    ) {
        guard
            let textView = scroll.documentView as? NSTextView
        else { return }
        textView.setAccessibilityLabel(spokenName)
        context.coordinator.text = $text
        context.coordinator.apply(text, to: textView)
    }

    /// Writes `text` into the view keeping the caret where it was,
    /// clamped to the new length; a bare `string` write moves the
    /// caret to the end (#2768).
    static func replace(_ textView: NSTextView, with text: String) {
        guard textView.string != text else { return }
        let ranges = textView.selectedRanges
        textView.string = text
        let length = (text as NSString).length
        textView.selectedRanges = ranges.map {
            let range = $0.rangeValue
            let start = min(range.location, length)
            let end = min(range.location + range.length, length)
            return NSValue(
                range: NSRange(location: start, length: end - start)
            )
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        /// Bodies typed since an update last matched the view. An
        /// update equal to one is taken as a render behind the
        /// typing; an outside write landing before that match is
        /// lost (#2768).
        private var echoes: Set<String>
        /// Past this many, the set is a burst no render matched.
        private static let echoLimit = 32

        /// The view's own, so an outside write drops only its steps:
        /// they name ranges the new text may not have (#4152).
        let undo = UndoManager()

        func undoManager(for view: NSTextView) -> UndoManager? { undo }

        init(text: Binding<String>) {
            self.text = text
            echoes = [text.wrappedValue]
            super.init()
            // The view sends no change notice for these two (measured
            // on macOS 27.3), so the draft would keep the undone text.
            for name in [
                Notification.Name.NSUndoManagerDidUndoChange,
                .NSUndoManagerDidRedoChange,
            ] {
                NotificationCenter.default.addObserver(
                    self,
                    selector: #selector(undone),
                    name: name,
                    object: undo
                )
            }
        }

        weak var textView: NSTextView?

        @objc private func undone() {
            if let textView { report(textView) }
        }

        /// Writes SwiftUI's value into the view unless it is a late
        /// echo of the view's own typing.
        func apply(_ value: String, to textView: NSTextView) {
            if textView.string == value || !echoes.contains(value) {
                echoes = [value]
                if textView.string != value { undo.removeAllActions() }
                LuaSourceEditor.replace(textView, with: value)
            }
        }

        func textDidChange(_ notification: Notification) {
            guard
                let textView = notification.object
                    as? NSTextView
            else { return }
            report(textView)
        }

        private func report(_ textView: NSTextView) {
            if echoes.count >= Self.echoLimit { echoes.removeAll() }
            echoes.insert(textView.string)
            text.wrappedValue = textView.string
        }
    }
}
