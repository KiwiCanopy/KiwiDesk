import AppKit
import KiwiDeskCore
import SwiftUI

/// Icon picker for mode and space icons supporting emoji and SF Symbols
/// (`IconCatalog`, #68 §6.4).
struct IconPicker: View {
    @Binding var icon: String
    /// How the popover header previews the selection.
    var preview: IconPreview = .menuBar
    /// SF Symbols alone — a shortcut's symbol is a symbol name
    /// (#2544): no Emoji tab, no text, Recents filtered.
    var symbolsOnly = false
    /// What an empty icon draws as, where it means a default.
    var placeholder: String?
    /// Text an empty icon draws instead — a Space's own identifier,
    /// as the Space Bar draws it (#2737).
    var emptyText: String?
    /// The icon alone in a 28 pt square, for a row whose title needs
    /// the width (#4152).
    var compact = false

    @State private var showing = false
    @State private var search = ""
    @FocusState private var searchFocused: Bool
    @State private var tab: IconTab = .resting

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 6),
        count: 7
    )

    var body: some View {
        trigger
            // A glyph-only label names nothing (#812).
            .accessibilityLabel(chooseHelp)
            .popover(isPresented: $showing) {
                popover.settingsPopoverChrome()
            }
            // Every open starts in one resting shape (#1357, #1379):
            // the search cleared and the tab back on Symbols, on a
            // choice, the clear button and a dismissal alike.
            .onChange(of: showing) { _, isShowing in
                if !isShowing {
                    search = ""
                    tab = .resting
                }
            }
    }

    @ViewBuilder private var trigger: some View {
        if compact {
            Button {
                showing = true
            } label: {
                glyph
                    .frame(width: Self.compactSide, height: Self.compactSide)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .iconButtonAffordance(chooseHelp, padding: 0)
        } else {
            Button {
                showing = true
            } label: {
                HStack(spacing: 4) {
                    // Fixed glyph slot: every picker button is
                    // the same size whether it holds an emoji, a
                    // symbol, or nothing yet.
                    triggerGlyph.frame(width: 20)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            // A button opening a picker of its own wears the pop-up
            // trigger's face, as the Font and app pickers do (#2777).
            .settingsPopUpTrigger()
            // Large like the menu pickers beside it (the space
            // row's mode dropdown): the trigger is a chooser
            // button and must sit level with that family, even
            // though what it opens is a popover browser, not a
            // menu.
            .controlSize(.large)
            .help(chooseHelp)
        }
    }

    nonisolated static let compactSide: CGFloat = 28

    private var glyph: some View {
        IconGlyphLabel(
            icon: icon,
            placeholder: placeholder,
            emptyText: emptyText
        )
        .foregroundStyle(
            icon.isEmpty && placeholder != nil
                ? AnyShapeStyle(SettingsTheme.ink3)
                : AnyShapeStyle(.foreground)
        )
    }

    /// The trigger's face marks disabled by ink, which an emoji
    /// takes no notice of (#4432).
    @ViewBuilder private var triggerGlyph: some View {
        if icon.unicodeScalars.contains(where: {
            $0.properties.isEmojiPresentation || $0.value == 0xFE0F
        }) {
            glyph.dimsWhenDisabled()
        } else {
            glyph
        }
    }

    private var chooseHelp: String {
        L("icon_picker.choose.help", "Choose an icon")
    }

    // MARK: - Popover

    private var popover: some View {
        VStack(spacing: 8) {
            previewHeader
            HStack(spacing: 8) {
                TextField(
                    L(
                        "icon_picker.search.placeholder",
                        "Search icons"
                    ),
                    text: $search
                )
                .textFieldStyle(.roundedBorder)
                .focused($searchFocused)
                .onSubmit { chooseFirst() }
                clearButton
            }
            if search.trimmed.isEmpty, !symbolsOnly {
                SegmentedPicker(
                    selection: $tab,
                    options: IconTab.allCases.map {
                        ($0.title, $0)
                    }
                )
                // Named outside the track, as the header's
                // mode segment is (#812).
                .accessibilityLabel(
                    L("icon_picker.tabs_ax", "Icon source")
                )
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if search.trimmed.isEmpty {
                        gridSection(
                            L("icon_picker.recents", "Recents"),
                            choices: recentChoices
                        )
                        // The tabs name the grid where they draw.
                        gridSection(
                            symbolsOnly ? IconTab.symbols.title : nil,
                            choices: symbolsOnly
                                ? IconCatalog.symbols : tab.choices
                        )
                    } else {
                        // Search is global: both
                        // vocabularies, symbols first for
                        // the tab's reason, the tabs stand
                        // back.
                        specialResults
                        noMatch
                        gridSection(
                            L("icon_picker.symbols", "Symbols"),
                            choices: filtered(
                                IconCatalog.symbols
                            )
                        )
                        if !symbolsOnly {
                            gridSection(
                                L("icon_picker.emoji", "Emoji"),
                                choices: filtered(
                                    IconCatalog.emoji
                                )
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(12)
        .frame(width: 340, height: 400)
        .onAppear { searchFocused = true }
    }

    // MARK: - Result sections

    /// Result escape hatches for plain text and raw SF Symbol names
    /// (#68 §6.4).
    @ViewBuilder private var specialResults: some View {
        let query = search.trimmed
        if !query.isEmpty {
            HStack(spacing: 8) {
                if Self.takesText(query, symbolsOnly: symbolsOnly) {
                    Button {
                        choose(query)
                    } label: {
                        Label(
                            L(
                                "icon_picker.use_as_text",
                                "Use \u{201C}%1$@\u{201D} as "
                                    + "text",
                                query
                            ),
                            systemImage: "textformat"
                        )
                    }
                    .settingsActionButton()
                }
                if Self.isUnlistedSymbol(query) {
                    Button {
                        choose(query)
                    } label: {
                        Label {
                            Text(query).monospaced()
                        } icon: {
                            Image(systemName: query)
                        }
                    }
                }
            }
            .settingsActionButton()
            .font(.caption)
        }
    }

    /// Names the way past the curated list, where that list ends.
    @ViewBuilder private var noMatch: some View {
        if Self.firstResult(search, symbolsOnly: symbolsOnly) == nil {
            Text(
                L(
                    "icon_picker.no_match",
                    "No matching icons. You can also type any "
                        + "SF Symbol name."
                )
            )
            .font(.callout)
            .foregroundStyle(SettingsTheme.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 6)
        }
    }

    @ViewBuilder private func gridSection(
        _ title: String?,
        choices: [IconChoice]
    ) -> some View {
        if !choices.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                if let title {
                    Text(title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(choices) { choice in
                        cell(choice.glyph)
                    }
                }
            }
        }
    }

    /// Clear button to reset icon to default (#68 §6.4).
    private var clearButton: some View {
        Button {
            icon = ""
            showing = false
        } label: {
            Image(systemName: "circle.slash")
                .foregroundStyle(.secondary)
        }
        .settingsActionButton()
        .help(clearHelp)
        .accessibilityLabel(clearHelp)
        .disabled(icon.isEmpty)
    }

    private var clearHelp: String {
        L(
            "icon_picker.clear.help",
            "Remove icon (use the default)"
        )
    }

    private func cell(_ glyph: String) -> some View {
        let marked = !icon.isEmpty && glyph == icon
        return Button {
            choose(glyph)
        } label: {
            IconGlyphLabel(icon: glyph)
        }
        .buttonStyle(IconCellStyle(marked: marked))
        .help(glyph)
        .accessibilityLabel(glyph)
        .accessibilityAddTraits(marked ? .isSelected : [])
    }

    // MARK: - Data

    private var recentChoices: [IconChoice] {
        IconCatalog.recents()
            .filter { !symbolsOnly || isSymbolName($0) }
            .prefix(IconCatalog.recentsShown)
            .map { IconChoice($0, "") }
    }

    private func filtered(
        _ choices: [IconChoice]
    ) -> [IconChoice] {
        let query = search.trimmed
        guard !query.isEmpty else { return choices }
        return choices.filter { $0.matches(query) }
    }

    private func isSymbolName(_ name: String) -> Bool {
        KiwiCore.iconIsSymbol(name)
    }

    /// Return takes the first result drawn; an empty search has none.
    private func chooseFirst() {
        if let first = Self.firstResult(search, symbolsOnly: symbolsOnly) {
            choose(first)
        }
    }

    private func choose(_ value: String) {
        icon = value
        IconCatalog.noteRecent(value)
        showing = false
    }
}
