import KiwiDeskCore
import SwiftUI

/// Leading readout and unsaved-changes diff popover for `SettingsFooter`
/// (#516, `SettingsDiffRowSource`).
extension SettingsFooter {
    /// Readout displaying change count and drift/scope captions
    /// (#516 keeps them visible, never hover-only). The N is the
    /// ROW count of the very list the popover renders — one
    /// source: `draftChangeCount` counts distinct settings, and a
    /// per-instance family made the pill say "1" over a three-row
    /// list (owner 2026-08-10).
    var leadingReadout: some View {
        let rows = SettingsDiffRowSource.rows(for: model)
        return VStack(alignment: .leading, spacing: 2) {
            if !rows.isEmpty {
                countButton(count: rows.count)
            } else {
                Text(countLine(count: 0))
                    .foregroundStyle(SettingsTheme.savePillInk)
            }
            if model.primarySaveAction == .saveGlobalsOnly {
                caption(pausedScopeCaption)
            }
        }
    }

    /// Button opening the unsaved-changes popover.
    private func countButton(count: Int) -> some View {
        let whole = countLine(count: count)
        let drawn = countLine(count: count, fitted: true)
        return Button {
            unsavedPopoverShown = true
        } label: {
            HStack(spacing: SavePillFit.chevronGap) {
                Text(drawn)
                    .lineLimit(1)
                    .foregroundStyle(SettingsTheme.savePillInk)
                Image(systemName: "chevron.up")
                    .font(
                        .system(size: SavePillFit.chevron, weight: .semibold)
                    )
                    .foregroundStyle(
                        SettingsTheme.savePillInk.opacity(0.65)
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pillHoverWash()
        .accessibilityLabel(whole)
        .help(drawn == whole ? Self.listHelp : whole + "\n" + Self.listHelp)
        .popover(
            isPresented: $unsavedPopoverShown,
            arrowEdge: .top
        ) {
            unsavedPopover
        }
    }

    private static var listHelp: String {
        L("footer.unsaved.help", "Click for the list of changes.")
    }

    /// Popover listing individual uncommitted setting diffs
    /// (`SettingsDiffJump`).
    private var unsavedPopover: some View {
        ScrollView {
            SettingsDiffRowsView(
                rows: SettingsDiffRowSource.rows(for: model),
                keep: liveKeep,
                revert: DiffRowRevert(model: model, alwaysVisible: true)
            ) { row in
                unsavedPopoverShown = false
                model.jump(to: row)
            }
            .padding(14)
        }
        .frame(width: 340)
        .frame(maxHeight: 360)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(
                SettingsTheme.savePillInk.opacity(0.65)
            )
    }

    /// With `fitted`, the profile's name is cut to the pill's room.
    func countLine(count: Int, fitted: Bool = false) -> String {
        guard count > 0 else {
            // The retired docked footer's key: identical English,
            // ten shipped translations (review 2026-08-10).
            return L(
                "footer.unsaved_changes",
                "Unsaved changes"
            )
        }
        if let target = editTargetName {
            let line = { Self.countLine(count, to: $0) }
            return line(
                fitted
                    ? SavePillFit.name(target, column: column, line: line)
                    : target
            )
        }
        return count == 1
            ? L(
                "footer.unsaved.count_one",
                "%1$d unsaved change",
                count
            )
            : L(
                "footer.unsaved.count",
                "%1$d unsaved changes",
                count
            )
    }

    static func countLine(_ count: Int, to target: String) -> String {
        count == 1
            ? L(
                "footer.unsaved.count_one_to",
                "%1$d unsaved change to %2$@",
                count,
                target
            )
            : L(
                "footer.unsaved.count_to",
                "%1$d unsaved changes to %2$@",
                count,
                target
            )
    }

    /// Spoken VoiceOver description when pill appears (#812).
    var appearanceSentence: String {
        guard let target = editTargetName else {
            return countLine(count: 0)
        }
        return L(
            "footer.unsaved.to",
            "Unsaved changes to %1$@",
            target
        )
    }

    /// The live rows' Keep, on the live target alone (#2368).
    private var liveKeep: LiveKeep? {
        guard model.target == .live, let profile = model.activeProfile
        else { return nil }
        return LiveKeep(
            profile: profile,
            refusals: model.liveKeepRefusals
        ) { [model] ids in
            model.keepLive(ids)
        }
    }

    private var editTargetName: String? {
        if model.editingLua { return "init.lua" }
        return model.editingProfile ?? model.activeProfile
    }
}

/// Hover highlight on pill dark chrome (#1069): every text action
/// in the pill but the accent Save; a disabled one does not react,
/// and the pointing hand stays a link's.
private struct PillHoverWash: ViewModifier {
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(
                        SettingsTheme.savePillInk.opacity(
                            hovering && isEnabled ? 0.14 : 0
                        )
                    )
            )
            .padding(.horizontal, -6)
            .padding(.vertical, -3)
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.12),
                value: hovering
            )
            .onHover { hovering = $0 }
    }
}

extension View {
    /// The save pill's hover wash (`PillHoverWash`).
    func pillHoverWash() -> some View {
        modifier(PillHoverWash())
    }
}
