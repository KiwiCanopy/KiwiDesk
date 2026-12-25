import KiwiDeskCore
import SwiftUI

/// Opens an end key's action picker, keyed by the node (#843).
struct SequencePickRequest: Identifiable, Equatable {
    let id: UUID
}

/// The one catalogue-backed action picker (#1871, owner 2026-11-09;
/// #3162; #3199 ▸ Ruling): a search field over the whole
/// catalogue in the page's groups, opened on the current pick, with
/// the caller's pinned entries above and "App…" and "Lua…" below the
/// scrolling list — or the pinned entries alone, where the caller
/// offers no catalogue (a gesture's families, a drag's grabs). ↑/↓
/// and real pointer motion move one cursor
/// (`SequenceActionMenu+Cursor`); Return picks it. The trigger is the
/// row's one container on the plain pop-up face; a gesture's Lua action
/// is dashed and opens the Lua popover instead (`onEditLua`).
struct SequenceActionMenu: View {
    let face: SequencePickFace
    let catalog: SequenceActionCatalog
    /// What VoiceOver calls the trigger.
    let spokenLabel: String
    /// Above the list: "Extend Sequence", or a gesture's families.
    let pins: [SequencePickPin]
    /// Whether the catalogue, App… and Lua… are offered at all.
    var showsCatalogue = true
    /// Whether the trigger leads with its kind's symbol: an action's
    /// catalogue glyph, or a Lua key's icon, Lua's mark without one.
    /// A key sequence row's alone: #3241 rules that card, and the
    /// gesture rows keep their faces.
    var marksKind = false
    /// Set, the trigger is a gesture row's plain pop-up in this ink:
    /// no box, the hover plate alone (#4152 ▸ lane 5).
    var plainInk: Color?
    let onPick: (NavCommand) -> Void
    /// App… and Lua… are offered only where the caller takes them,
    /// and a Lua action wears the dashed container only where it
    /// can be edited (#3183: no affordance for a missing channel).
    var onApp: (() -> Void)?
    /// "Shortcut…": the Apple Shortcuts list (#3526).
    var onShortcut: (() -> Void)?
    var onLua: (() -> Void)?
    /// A click on a Lua key's dashed container.
    var onEditLua: (() -> Void)?

    /// Open while set; the row's "Change action…" sets it too.
    @Binding var request: SequencePickRequest?
    @State var search = ""
    @State var cursor = DropdownCursor<SequencePickSlot>()
    /// Where the list scrolls — set by the keyboard alone, so the
    /// pointer never scrolls the list out from under itself.
    @State var scrollTarget: SequencePickSlot?
    @FocusState private var searchFocused: Bool

    var body: some View {
        trigger
            .accessibilityLabel(spokenLabel)
            .accessibilityValue(title)
            .popover(item: $request) { _ in
                // A caller's ink dims its trigger, never the picker
                // it opens (#3321).
                content
                    .foregroundStyle(SettingsTheme.ink)
                    .settingsPopoverChrome()
            }
            // Every open starts with an empty search (#1357).
            .onChange(of: request) { _, open in
                if open == nil { search = "" } else { opened() }
            }
    }

    private var popover: some View {
        let groups = shownGroups
        return VStack(spacing: 6) {
            TextField(
                L("shortcuts.sequence.search", "Search actions"),
                text: $search
            )
            .textFieldStyle(.roundedBorder)
            .focused($searchFocused)
            .onSubmit { commit(groups) }
            .onKeyPress(.downArrow) { move(1, in: groups) }
            .onKeyPress(.upArrow) { move(-1, in: groups) }
            .onChange(of: search) { _, _ in searched() }
            ForEach(pins) { pin in
                pinned(
                    .pinned(pin.id),
                    pin.title,
                    symbol: pin.symbol,
                    picked: pin.picked
                )
            }
            Divider()
            list(groups)
            if onApp != nil || onShortcut != nil || onLua != nil {
                Divider()
            }
            if onApp != nil {
                pinned(.app, Self.appLabel, symbol: Self.appSymbol)
            }
            if onShortcut != nil {
                pinned(
                    .shortcut,
                    Self.shortcutLabel,
                    symbol: AppleShortcutAction.symbol
                )
            }
            if onLua != nil {
                pinned(
                    .lua,
                    Self.luaLabel,
                    symbol: Self.luaSymbol,
                    picked: marksKind && face.kind == .custom
                )
            }
        }
        .padding(Self.inset)
        .frame(width: Self.width, height: 360)
        .onAppear { searchFocused = true }
    }

    /// The popover's content: the searchable picker, or the pinned
    /// entries alone where the caller offers no catalogue.
    @ViewBuilder private var content: some View {
        if showsCatalogue { popover } else { pinsOnly }
    }

    /// A pinned-only picker: no search, no catalogue (#3199 ▸ Help,
    /// not in-picker hints), and the one cursor the keyboard moves
    /// and Return picks, as the searchable picker's does.
    private var pinsOnly: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(pins) { pin in
                pinned(
                    .pinned(pin.id),
                    pin.title,
                    symbol: pin.symbol,
                    picked: pin.picked
                )
            }
        }
        .padding(10)
        .frame(width: 260)
        .focusable()
        .focused($searchFocused)
        .onKeyPress(.downArrow) { move(1, in: []) }
        .onKeyPress(.upArrow) { move(-1, in: []) }
        .onKeyPress(.return) {
            commit([])
            return .handled
        }
        // A keyboard open takes the cursor; a click draws no ring
        // around the list (#991, `ClickBornFocus`).
        .onAppear {
            if !ClickBornFocus.isClickBorn(focusMayBeADescendant: false) {
                searchFocused = true
            }
        }
    }

    @ViewBuilder private func list(
        _ groups: [SequenceActionCatalog.Group]
    ) -> some View {
        if groups.isEmpty {
            Text(
                L(
                    "shortcuts.sequence.no_match",
                    "No action matches \u{201C}%1$@\u{201D}",
                    search.trimmed
                )
            )
            .font(.callout)
            .foregroundStyle(SettingsTheme.ink3)
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: .top
            )
            .padding(.top, 8)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(groups) { group in
                            Text(group.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(SettingsTheme.ink3)
                                .padding(.top, 6)
                                .padding(.bottom, 2)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(group.commands) { command in
                                row(command)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // A row's scroll id is its command's Lua, the ForEach's.
                .onChange(of: scrollTarget) { _, slot in
                    guard case .command(let lua) = slot else { return }
                    proxy.scrollTo(lua, anchor: .center)
                }
                // Opened scrolled to the current pick.
                .onAppear {
                    if case .command(let lua) = scrollTarget {
                        proxy.scrollTo(lua, anchor: .center)
                    }
                }
            }
        }
    }

    private func row(_ command: NavCommand) -> some View {
        let slot = SequencePickSlot.command(command.lua)
        let onCursor = cursor.highlighted == slot
        let picked = face.kind != .custom && command.runs(face.lua)
        return Button {
            pick(command)
        } label: {
            SequenceActionRowLabel(
                title: bolded(command.resolvedLabel),
                picked: picked
            ) {
                catalogueGlyph(command)
            }
            .foregroundStyle(DropdownRowStyle.ink(onCursor))
            .contentShape(Rectangle())
            .padding(.vertical, 3)
            .padding(.horizontal, Self.rowInset)
        }
        .buttonStyle(.plain)
        .dropdownCursorRow(onCursor) { hover(slot) }
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    /// A catalogue row's glyph, the Shortcuts catalogue's own for its
    /// command, in the pinned rows' 16 pt column; a command with none
    /// keeps the empty column, so the titles stay aligned (#3283).
    @ViewBuilder private func catalogueGlyph(
        _ command: NavCommand
    ) -> some View {
        if let glyph = ShortcutsReferenceBuilder.icon(for: command) {
            ShortcutGlyphView(glyph: glyph)
                .font(.caption.weight(.semibold))
        } else {
            Color.clear
                .frame(
                    width: ShortcutGlyphView.rowSide,
                    height: ShortcutGlyphView.rowSide
                )
        }
    }

    private func pinned(
        _ slot: SequencePickSlot,
        _ label: String,
        symbol: String,
        picked: Bool = false
    ) -> some View {
        let onCursor = cursor.highlighted == slot
        return Button {
            take(slot, in: shownGroups)
        } label: {
            // The check column the catalogue rows keep, so a picked
            // pin keeps its own glyph (#3281).
            SequenceActionRowLabel(
                title: AttributedString(label),
                picked: picked
            ) {
                GlyphImage(symbol)
                    .font(.caption.weight(.semibold))
                    .frame(
                        width: ShortcutGlyphView.rowSide,
                        height: ShortcutGlyphView.rowSide
                    )
                    .accessibilityHidden(true)
            }
            .foregroundStyle(DropdownRowStyle.ink(onCursor))
            .contentShape(Rectangle())
            .padding(.vertical, 3)
            .padding(.horizontal, Self.rowInset)
        }
        .buttonStyle(.plain)
        .dropdownCursorRow(onCursor) { hover(slot) }
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    /// `label` with the query's match in bold, as the Shortcuts
    /// side draws a hit.
    private func bolded(_ label: String) -> AttributedString {
        var text = AttributedString(label)
        guard
            let range = ShortcutsSheet.matchRange(
                of: search.trimmed,
                in: label
            ),
            let lower = AttributedString.Index(range.lowerBound, within: text),
            let upper = AttributedString.Index(range.upperBound, within: text)
        else { return text }
        text[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
        return text
    }

    /// The searchable picker's width: the room its titles had before
    /// the glyph column (#3283), plus the column and its row gap.
    static let width: CGFloat = 280 + ShortcutGlyphView.rowSide + 6
    /// The searchable picker's padding, and a row's own.
    static let inset: CGFloat = 12
    static let rowInset: CGFloat = 4

    /// Drawn after a `plus` mark: "+ Extend Sequence" (#3162).
    static var branchLabel: String {
        L("shortcuts.sequence.opens_more", "Extend Sequence")
    }

    static var appLabel: String {
        L("shortcuts.sequence.app", "App…")
    }

    /// Lua's mark: the "Lua…" entry's and a Lua key's (#3241).
    static let luaSymbol = "chevron.left.forwardslash.chevron.right"
    /// App… before an app is chosen (#3321 ▸ Ruling, owner).
    static let appSymbol = "plus.square.on.square"

    static var shortcutLabel: String {
        L("shortcuts.sequence.apple_shortcut", "Apple Shortcut…")
    }

    static var luaLabel: String {
        L("shortcuts.sequence.lua", "Lua…")
    }
}
