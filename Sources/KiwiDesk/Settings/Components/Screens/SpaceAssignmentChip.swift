import Foundation
import KiwiDeskCore
import SwiftUI

/// One space's resolved placement: which screen it lands on and
/// whether a pin put it there.
struct SpaceAssignment: Identifiable, Hashable {
    enum Kind: Hashable {
        case pinned
        /// No pin: it follows the main screen (#3805).
        case unpinned
    }

    let space: SpaceID
    let kind: Kind
    var id: String { space.raw }
}

/// Space chip displaying placement on a screen card (#758).
///
/// Supports drag, context menu, VoiceOver actions, and keyboard menu chord
/// via `.rowActions` (#678, #845).
/// A pinned chip clears to follow the main screen via its corner
/// badge.
struct SpaceAssignmentChip: View {
    @ObservedObject var model: SettingsModel
    let space: SpaceID
    let kind: SpaceAssignment.Kind
    /// Target screens for move actions in picture order.
    let displays: [Display]
    @FocusState private var focused: Bool
    @State private var hovering = false
    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion

    var body: some View {
        capsule
            .overlay(alignment: .topTrailing) { clearBadge }
            .fixedSize()
            // The badge is a REMOVE affordance; snapshotted into
            // the lifted chip it reads as "release to clear the
            // pin", which is the opposite of what the drag does.
            .draggable(DraggableSpace(raw: space.raw)) { capsule }
            .help(
                L(
                    "monitor_chip.help_full",
                    "%1$@\n%2$@",
                    space.raw,
                    hint
                )
            )
            .accessibilityLabel(space.raw)
            .accessibilityValue(hint)
            .focusable()
            .focused($focused)
            // A click must not ring the chip (#996 ruling,
            // owner 2026-09-01). Wired here rather than shared:
            // a modifier handed the binding never fires.
            .onChange(of: focused) { _, now in
                guard now,
                    ClickBornFocus.isClickBorn(
                        focusMayBeADescendant: false
                    )
                else {
                    return
                }
                focused = false
            }
            .rowActions { menu }
            .onHover { hovering = $0 }
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.12),
                value: hovering
            )
    }

    private var capsule: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 8))
            }
            if let spaceIcon = model.config.settings
                .spaceIcons[space]
            {
                IconGlyphLabel(icon: spaceIcon)
                    .font(.system(size: 10))
                    // Glyph outranks name on overflow (#545).
                    .layoutPriority(1)
            }
            Text(space.raw)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 120, alignment: .leading)
        }
        .padding(.leading, 8)
        .padding(.trailing, isUnpinned ? 8 : 14)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(
                .tint.opacity(
                    SpaceChipTint.fill(
                        unpinned: isUnpinned,
                        hovering: hovering
                    )
                )
            )
        )
        // ONE weight for every kind, the kind moving the alpha
        // alone: a closed full-perimeter edge is what makes a
        // chip read as a piece lying on the plate rather than
        // ink printed on it, which is the rest half of the drag
        // affordance (#1240). The pinned chip drew the FAINTER
        // edge at half a point, which is a half-pixel at 1x.
        .overlay(
            Capsule().strokeBorder(
                .tint.opacity(
                    SpaceChipTint.stroke(
                        unpinned: isUnpinned,
                        hovering: hovering
                    )
                ),
                lineWidth: 1
            )
        )
        // A CONCRETE ink, not `.secondary`: a hierarchical ink is
        // derived from the container's foreground, and this chip
        // renders inside two overflow popovers as well as the
        // card, so the faintest kind dimmed further wherever an
        // ancestor set one (gui-colour.md ▸ prefer a concrete ink).
        .foregroundStyle(
            isUnpinned
                ? AnyShapeStyle(SettingsTheme.ink2)
                : AnyShapeStyle(.primary)
        )
    }

    private var isUnpinned: Bool { kind == .unpinned }

    /// Clear-pin button overlay on trailing-top corner (#758).
    @ViewBuilder private var clearBadge: some View {
        if !isUnpinned {
            Button {
                clear()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 9))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(
                        SettingsTheme.card,
                        SettingsTheme.ink2
                    )
                    .frame(width: 16, height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .iconButtonAffordance(
                L("monitors.follow_main.label", "Follow the main screen")
            )
            .offset(x: 4, y: -2)
        }
    }

    /// Semantic micro-icon for assignment kind (#678).
    private var icon: String? {
        switch kind {
        case .pinned: return "pin.fill"
        case .unpinned: return "arrow.right"
        }
    }

    private var hint: String {
        switch kind {
        case .pinned:
            return L(
                "monitor_chip.hint.pinned",
                "Pinned to this screen — drag to move, or pick "
                    + "\u{201C}Follows main screen\u{201D} in its menu "
                    + "to unpin"
            )
        case .unpinned:
            return L(
                "monitor_chip.hint.main",
                "Follows main screen — drag to a screen to pin it"
            )
        }
    }

    @ViewBuilder private var menu: some View {
        Button(SpaceScreenChoice.followsMain.title(in: model)) {
            clear()
        }
        .disabled(isUnpinned)
        // Every screen, and every area of a split one (#3517), but
        // the one the Space is pinned to.
        let elsewhere = model.areaKeys.filter { $0 != currentKey }
        if !elsewhere.isEmpty {
            Divider()
            ForEach(elsewhere, id: \.self) { key in
                Button(moveTitle(key)) {
                    model.place(space, .screen(key))
                }
            }
        }
    }

    private var currentKey: String? {
        isUnpinned ? nil : model.pin(of: space).map(model.resolvedPin)
    }

    /// "Move to" a screen, save where an unpinned Space already
    /// shows: the main screen's first area, which it pins to.
    private func moveTitle(_ key: String) -> String {
        let name = SpaceScreenChoice.screen(key).title(in: model)
        let area = ScreenAreaKey(parsing: key)
        guard isUnpinned, area.areaID == 0,
            area.fingerprint == model.mainDisplay?.fingerprint
        else {
            return L("monitor_chip.move_to", "Move to %1$@", name)
        }
        return L("monitor_chip.pin_to", "Pin to %1$@", name)
    }

    private func clear() {
        model.place(space, .followsMain)
    }
}
