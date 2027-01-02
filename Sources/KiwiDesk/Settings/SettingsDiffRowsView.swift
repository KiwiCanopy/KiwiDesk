import KiwiDeskCore
import SwiftUI

/// Draft diff change list view with navigation jumps
/// (`SettingsDiffRow`, #678 turn 9).
struct SettingsDiffRowsView: View {
    var rows: [SettingsDiffRow]
    /// The live rows' Keep, where this list offers one (#2368).
    var keep: LiveKeep? = nil
    /// The draft rows' ↺, where this list offers one (#792).
    var revert: DiffRowRevert? = nil
    var jump: (SettingsDiffRow) -> Void
    /// The live section draws this many rows until opened (#2262).
    static let liveCap = 5
    @State var showsAllLive = false
    /// The live row whose Keep holds focus after a keep (#2368).
    @FocusState var focusedKeep: String?
    /// The draft row whose ↺ holds focus, which also draws it (#792).
    @FocusState var focusedRevert: String?
    /// The draft row under the pointer, whose ↺ the panel draws.
    @State private var hoveredRow: String?
    /// Rows a keyboard ↺ may hand focus to, nearest first.
    @State private var focusAfterRevert: [String] = []
    /// A group ↺ waiting on its question: the row and its list.
    @State private var pendingGroup:
        (row: SettingsDiffRow, shown: [SettingsDiffRow])?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            let drafts = rows.filter { $0.section == .draft }
            ForEach(drafts) { row in
                draftRow(row, among: drafts)
            }
            liveSection
        }
        .onChange(of: rows.map(\.id)) { _, _ in settleRevertFocus() }
        .alert(
            pendingGroup.map { GroupRevertWords.title(for: $0.row) } ?? "",
            isPresented: groupQuestionShown,
            presenting: pendingGroup?.row
        ) { row in
            Button(GroupRevertWords.confirm(for: row), role: .destructive) {
                confirmGroupRevert()
            }
            Button(L("footer.cancel", "Cancel"), role: .cancel) {}
        } message: { row in
            Text(GroupRevertWords.message(for: row))
        }
    }

    private var groupQuestionShown: Binding<Bool> {
        Binding(
            get: { pendingGroup != nil },
            set: { if !$0 { pendingGroup = nil } }
        )
    }

    /// A ↺ that takes its whole group asks first (owner,
    /// 2026-10-19); any other reverts at once.
    private func requestRevert(
        _ row: SettingsDiffRow,
        among shown: [SettingsDiffRow],
        with revert: DiffRowRevert
    ) {
        if revert.takesGroup(row) {
            pendingGroup = (row, shown)
        } else {
            revertRow(row, among: shown, with: revert)
        }
    }

    private func confirmGroupRevert() {
        guard let pending = pendingGroup, let revert else { return }
        pendingGroup = nil
        revertRow(pending.row, among: pending.shown, with: revert)
    }

    /// A draft row, with its ↺ where it has a way back (#792).
    @ViewBuilder
    private func draftRow(
        _ row: SettingsDiffRow,
        among shown: [SettingsDiffRow]
    ) -> some View {
        if let revert, revert.can(row) {
            HStack(spacing: 6) {
                rowButton(row)
                RowRevertButton(
                    row: row,
                    group: revert.takesGroup(row),
                    others: revert.companions(row)
                ) {
                    requestRevert(row, among: shown, with: revert)
                }
                .focused($focusedRevert, equals: row.id)
                .opacity(showsRevert(row, revert) ? 1 : 0)
            }
            .onHover { inside in
                if inside {
                    hoveredRow = row.id
                } else if hoveredRow == row.id {
                    hoveredRow = nil
                }
            }
            .rowActions {
                // A menu row: the style is the menu's.
                Button(DiffRowRevert.actionName) {
                    requestRevert(row, among: shown, with: revert)
                }
                .buttonStyle(.plain)
            }
        } else {
            rowButton(row)
        }
    }

    private func showsRevert(
        _ row: SettingsDiffRow,
        _ revert: DiffRowRevert
    ) -> Bool {
        revert.alwaysVisible || hoveredRow == row.id
            || focusedRevert == row.id
    }

    /// Reverts one row. Under a keyboard press focus moves to the
    /// nearest row's ↺ still drawn after the revert, which may take
    /// a neighbour with it: the candidates are read before the row
    /// goes (#816), the survivor once the list has redrawn.
    private func revertRow(
        _ row: SettingsDiffRow,
        among shown: [SettingsDiffRow],
        with revert: DiffRowRevert
    ) {
        let ids = shown.map(\.id)
        let at = ids.firstIndex(of: row.id) ?? ids.count
        // The row itself first: a ↺ that leaves it standing keeps
        // focus where it was.
        let candidates =
            [row.id] + Array(ids.suffix(from: min(at + 1, ids.count)))
            + ids.prefix(at).reversed()
        revert.perform(row)
        guard SettingsInputSource.movesFocus else { return }
        focusAfterRevert = candidates
        // A revert that redraws no row id settles here, so the
        // candidates never wait for an unrelated later change.
        Task { @MainActor in settleRevertFocus() }
    }

    /// Focuses the first candidate whose ↺ the redrawn list draws.
    private func settleRevertFocus() {
        guard !focusAfterRevert.isEmpty, let revert else { return }
        let next = focusAfterRevert.compactMap { id in
            rows.first { $0.id == id && $0.section == .draft }
        }.first(where: revert.can)
        focusAfterRevert = []
        if let next { focusedRevert = next.id }
    }

    func rowButton(_ row: SettingsDiffRow) -> some View {
        Button {
            jump(row)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // The list is the one place a change is named, so the
                // label wraps (owner eyeball, 2026-10-20).
                Text(row.label)
                    .foregroundStyle(SettingsTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                // The profiles a folded change also reached (#792).
                if let reach = row.reach {
                    Text(reach)
                        .foregroundStyle(SettingsTheme.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                valueReadout(row)
            }
            .font(.callout)
            .padding(.vertical, 3)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .rowHoverHighlight()
        .padding(.horizontal, -6)
        .help(Self.fullText(row))
        .accessibilityElement(children: .combine)
    }

    /// The row in full, for its hover text.
    static func fullText(_ row: SettingsDiffRow) -> String {
        let change =
            row.changeNote
            ?? "\(row.oldValue ?? unsetMark) → \(row.newValue ?? unsetMark)"
        return [row.label, row.reach, change]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    /// Renders old -> new value change readout.
    @ViewBuilder
    private func valueReadout(
        _ row: SettingsDiffRow
    ) -> some View {
        if let note = row.changeNote {
            Text(note)
                .foregroundStyle(SettingsTheme.ink3)
        } else {
            // A value that is a choice's name wraps rather than lose
            // its end (#4608).
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(row.oldValue ?? Self.unsetMark)
                    .foregroundStyle(SettingsTheme.ink3)
                Text(verbatim: "→")
                    .foregroundStyle(SettingsTheme.ink3)
                Text(row.newValue ?? Self.unsetMark)
                    .fontWeight(.semibold)
                    .foregroundStyle(SettingsTheme.groupHeading)
            }
            .lineLimit(3)
            .multilineTextAlignment(.trailing)
        }
    }

    static var unsetMark: String {
        L("diff.value.unset", "—")
    }
}

/// Navigation anchor resolver for settings diff rows
/// (`SettingsAnchorPairingTests`).
@MainActor
enum SettingsDiffJump {
    /// Resolves target anchor for jumping to changed setting control.
    static func anchor(
        for row: SettingsDiffRow
    ) -> SettingsAnchor? {
        guard let area = row.key.placement.area else {
            return nil
        }
        var anchor = SettingsAnchor(
            destination: SettingsDestination(area: area)
        )
        // A layout's row draws no anchor of its own: its layout is
        // picked and its card is the landing (#4399).
        anchor.surface = SettingsSearchIndex.fallbackSurface(for: row.key)
        if anchor.surface == .main,
            !row.jumpsToAreaRoot,
            case .key(let labelKey) = row.key.text.label
        {
            anchor.anchor = labelKey
        }
        return anchor
    }
}
