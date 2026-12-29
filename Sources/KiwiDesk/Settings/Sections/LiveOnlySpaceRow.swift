import KiwiDeskCore
import SwiftUI

/// A live Space the profile does not hold (#1790), drawn view-only
/// after the profile's rows: a temporary Space, with the button that
/// adds it to the profile, or a held one (#1507). Never in the
/// draft, so every control shows the LIVE value and is greyed.
struct LiveOnlySpaceRow: View {
    let space: LiveOnlySpace
    var columns = SpaceRowColumns()
    /// Writes the Space into the live profile at once.
    let onAdd: () -> Void

    /// The row's reveal anchor — App Rules lands here.
    static func anchor(_ id: SpaceID) -> String {
        "spaces.live_only.\(id.raw)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: SpaceRowFit.gap) {
                HStack(spacing: SpaceRowFit.gap) {
                    Image(systemName: "line.3.horizontal")
                        .foregroundStyle(.secondary)
                        .frame(
                            width: ReorderHandle<SpaceID>.width,
                            height: 24
                        )
                        .dimsWhenDisabled()
                        .accessibilityHidden(true)
                    IconPicker(
                        icon: .constant(space.icon ?? ""),
                        preview: .chip,
                        compact: columns.compactIcon
                    )
                    Text(space.id.raw)
                        .frame(minWidth: 60, alignment: .leading)
                        .dimsWhenDisabled()
                }
                .modifier(GreyOut(active: true, help: lockedHelp))
                if !columns.chipsBelow { chip }
                Spacer(minLength: 0)
                HStack(spacing: SpaceRowFit.gap) {
                    modeReadout
                    Divider()
                        .frame(height: 16)
                        .padding(.horizontal, 2)
                    Image(systemName: "trash")
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 24)
                        .dimsWhenDisabled()
                        .accessibilityHidden(true)
                }
                .modifier(GreyOut(active: true, help: lockedHelp))
            }
            if columns.chipsBelow { chip.underSpaceName(columns) }
            if case .temporary = space.kind { addButton }
        }
        .padding(SpaceRowFit.inset)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(SettingsTheme.sunken)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(SettingsTheme.hairline)
        )
        .modifier(RowActionsIfTemporary(row: self))
        .rowAnchored(Self.anchor(space.id))
    }

    private var lockedHelp: String {
        switch space.kind {
        case .temporary:
            L(
                "spaces.temporary.locked.help",
                "Add this Space to the profile to change it"
            )
        case .held(let screen, let profile):
            LiveOnlySpaceChip.heldHelp(screen, profile)
        }
    }

    private var chip: some View { LiveOnlySpaceChip(kind: space.kind) }

    /// The live mode, as the profile row's picker draws it.
    private var modeReadout: some View {
        Picker("", selection: .constant(space.mode)) {
            ForEach(LayoutMode.allCases, id: \.self) { mode in
                Label(mode.displayName, systemImage: mode.symbol)
                    .tag(mode)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .neutralMenuLabel()
        .controlSize(.large)
        .frame(width: columns.menu)
        .accessibilityLabel(
            L("spaces.mode.help", "Layout mode for this Space")
        )
        .accessibilityValue(space.mode.displayName)
    }

    var addTitle: String {
        L(
            "spaces.add_to_profile",
            "Add Space %1$@ to this profile",
            space.id.raw
        )
    }

    var addButton: some View {
        Button(addTitle, action: onAdd)
            .settingsActionButton()
            .disabled(!space.canAdd)
            .help(
                space.canAdd
                    ? ""
                    : L(
                        "spaces.add_to_profile.no_profile",
                        "Save these Spaces as a profile first"
                    )
            )
    }
}

/// A temporary row's one action on every channel (#845); a held row
/// has none.
private struct RowActionsIfTemporary: ViewModifier {
    let row: LiveOnlySpaceRow

    @ViewBuilder
    func body(content: Content) -> some View {
        if case .temporary = row.space.kind {
            content.rowActions {
                Button(row.addTitle, action: row.onAdd)
                    .disabled(!row.space.canAdd)
            }
        } else {
            content
        }
    }
}
