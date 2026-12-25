import KiwiDeskCore
import SwiftUI

/// Search input field with keyboard navigation and shortcut hint (#90, #678,
/// `SettingsView.chrome`).
struct SettingsSearchField: View {
    @Binding var text: String
    /// Focus, owned by the caller: the field lives as long as the
    /// window, so it must NOT grab focus on appear — but ⌘K must
    /// put focus here from anywhere, and that shortcut belongs to
    /// the header. A `FocusState` binding is how the two share
    /// one focus.
    let focus: FocusState<Bool>.Binding
    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion
    /// Moves the highlighted result while focus stays in the
    /// field. No default value, deliberately: a default on a
    /// required collaboration is fail-open — a call site that
    /// forgot it would get a silently mouse-only field, the bug
    /// this parameter exists to fix. nil leaves the arrows to the
    /// caret.
    let onMove: ((MoveCommandDirection) -> Void)?
    /// Commits selection and performs search reveal.
    let onCommit: () -> Void
    /// Where a forward Tab goes; nil leaves Tab to the platform.
    /// The sidebar names its page list, which the key loop skips
    /// on its own (#4152 ▸ 2b, device 2026-12-23).
    let onTab: (() -> Void)?
    /// Whether to display ⌘K shortcut hint when empty and unfocused.
    let shortcutHint: Bool
    /// What the field is for: the window's search, or a page's
    /// filter (#4152).
    var purpose = Purpose.search

    struct Purpose {
        let symbol: String
        let prompt: String
        let clear: String
        /// The unfocused field's edge.
        var edge = Color.clear

        @MainActor static var search: Purpose {
            Purpose(
                symbol: "magnifyingglass",
                prompt: L("search.placeholder", "Search"),
                clear: L("search.clear", "Clear search")
            )
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: purpose.symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(SettingsTheme.ink3)
            field
            if !text.isEmpty {
                clearButton
            } else if shortcutHint, !focus.wrappedValue {
                Text("⌘K")
                    .font(.caption2)
                    .foregroundStyle(SettingsTheme.ink3)
            }
        }
        .padding(.horizontal, ChipMetrics.padH)
        .padding(.vertical, ChipMetrics.padV)
        .background(fieldShape)
        .inactiveDimmed()
    }

    private var field: some View {
        TextField(
            "",
            text: $text,
            prompt: Text(purpose.prompt)
                .foregroundStyle(SettingsTheme.ink3)
        )
        .textFieldStyle(.plain)
        .font(.body)
        .focused(focus)
        // Escape clears a query; on an EMPTY field it resigns
        // focus instead, or the offer panel that opens on focus
        // could not be closed from the keyboard (#1030).
        .onExitCommand {
            if text.isEmpty {
                focus.wrappedValue = false
            } else {
                text = ""
            }
        }
        // `onKeyPress`, not `onMoveCommand`: the latter has no
        // pass-through and would swallow ←/→, and the
        // `KeyEquivalent` overload matches whatever the modifiers
        // are — claiming ↑/↓ there also ate ⇧↑ and ⌘↑.
        .onKeyPress { press in
            // Subtracting, not `isEmpty`: AppKit reports an arrow
            // key with `.function` and `.numericPad` set, so an
            // isEmpty test refuses EVERY bare arrow and silently
            // kills the navigation this exists to restore — a
            // green build says nothing about it.
            guard
                press.modifiers.intersection(
                    [.shift, .command, .option]
                ).isEmpty
            else { return .ignored }
            switch press.key {
            case .upArrow:
                guard let onMove else { return .ignored }
                onMove(.up)
                return .handled
            case .downArrow:
                guard let onMove else { return .ignored }
                onMove(.down)
                return .handled
            case .tab:
                guard let onTab else { return .ignored }
                onTab()
                return .handled
            default:
                return .ignored
            }
        }
        .onSubmit(onCommit)
        .accessibilityLabel(purpose.prompt)
    }

    /// Clear text button affordance.
    private var clearButton: some View {
        Button {
            text = ""
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(SettingsTheme.ink2)
        }
        .buttonStyle(.plain)
        .iconButtonAffordance(purpose.clear)
    }

    /// Header chip-shaped background and custom focus ring (#1069).
    private var fieldShape: some View {
        ChipMetrics.shape
            .fill(SettingsTheme.sunken)
            // Full-strength accent: `.plain` removes the system
            // focus ring, so this stroke IS the focus indicator —
            // blended at 0.55 it measured 1.52:1, below what the
            // platform ring it replaces delivers.
            .overlay {
                ChipMetrics.shape
                    .strokeBorder(
                        focus.wrappedValue
                            ? SettingsTheme.accent
                            : purpose.edge,
                        lineWidth: focus.wrappedValue ? 3 : 1
                    )
            }
            .shadow(
                color: SettingsTheme.accent.opacity(
                    focus.wrappedValue ? 0.12 : 0
                ),
                radius: 2
            )
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.12),
                value: focus.wrappedValue
            )
    }
}
