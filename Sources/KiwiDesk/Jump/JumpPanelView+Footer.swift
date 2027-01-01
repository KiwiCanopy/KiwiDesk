import KiwiDeskCore
import SwiftUI

/// KiwiHub's footer row: the side's buttons at its edges and its
/// key hints between them. Its own view, so the held modifiers it
/// lights redraw it and never the panel (#4016).
struct JumpPanelFooter: View {
    @ObservedObject var model: JumpModel

    var body: some View {
        let selected = model.list.selected?.entry
        // An app row has no window to move or swap (#3704).
        let opens = model.selectionOpens
        // Nor has the line of More windows (#4539).
        let onMore = model.list.isOnMore
        return JumpFooterRow(
            footer: JumpFooter(
                scope: model.scope,
                sides: model.sides,
                modifiers: model.heldModifiers,
                heldNow: model.input.pressedModifiers,
                hasSelection: model.hasSelection,
                selectionSwaps: !opens && !onMore
                    && selected?.swapBlock == nil,
                selectionMoves: !opens && !onMore
                    && selected?.moveBlock == nil,
                selectionOpens: opens,
                moreOpen: onMore ? model.list.isMoreOpen : nil,
                opensNewWindow: model.opensNewWindow,
                quickCount: model.viewQuickCount,
                turnsOff: model.view?.selectionTurnsOff ?? false,
                naming: model.isNaming,
                desktops: model.desktops.map {
                    DesktopsFooterState($0.state, refusal: $0.refusal)
                },
                clipboard: model.clipboard.map(ClipboardFooterState.init),
                stripSteps: model.list.snapshot.apps.count > 1,
                lastAppCombo: model.lastAppCombo,
                layer: model.layerKeys,
                release: model.releasePasses ? nil : model.release,
                acts: model.footerActs,
                notice: model.acts.notice.map(JumpActText.notice)
                    ?? model.clipboard?.notice.map(ClipboardText.notice)
            ),
            // Spaces draws its tray, no button (#1229).
            carriesControls: model.scope == .view
                || model.scope == .shortcuts,
            leading: { footerLeading },
            trailing: { footerTrailing }
        )
    }

    @ViewBuilder private var footerLeading: some View {
        switch model.scope {
        case .windows, .clipboard:
            EmptyView()
        case .spaces:
            if let side = model.desktops, side.state.isCarrying {
                DesktopsTray(state: side.state, icons: side.icons)
            }
        case .shortcuts:
            if let name = model.shortcuts?.sheet.reference?.layerName,
                name != KeyLayer.defaultName
            {
                JumpLayerLabel(name: name)
            }
        case .view:
            let line = model.view?.selection?.line ?? .layout
            KeyPanelChordButton(
                title: ViewPickText.settings(line),
                chord: "⌘,",
                symbol: ViewPickText.destination(line).symbol,
                reserves: ViewPickText.settingsLabels
            ) { model.handle(.settings, repeated: false) }
        }
    }

    @ViewBuilder private var footerTrailing: some View {
        switch model.scope {
        case .windows, .spaces, .clipboard:
            EmptyView()
        case .shortcuts:
            KeyPanelChordButton(
                title: L(
                    "shortcuts.panel.edit_in_settings",
                    "Edit in Settings…"
                ),
                chord: "⌘,"
            ) { model.handle(.settings, repeated: false) }
        case .view:
            if let layout = model.view?.layout,
                let profile = layout.profile
            {
                KeyPanelChordButton(
                    title: LayoutPickText.keep,
                    chord: "⌘S",
                    hint: layout.keepArmed
                        ? LayoutPickText.keepHint(profile)
                        : LayoutPickText.keepSaved,
                    help: LayoutPickText.keepHint(profile)
                ) { model.handle(.keep, repeated: false) }
                .disabled(!layout.keepArmed)
            }
        }
    }
}

/// The footer row's shape: the side's controls at its edges and the
/// hints on the panel's midline (`JumpFooterMidline`), shedding from
/// the end where a locale's controls leave them too little room.
struct JumpFooterRow<Leading: View, Trailing: View>: View {
    let footer: JumpFooter
    /// Whether a side draws a button here: View and Shortcuts always
    /// do, Windows never.
    let carriesControls: Bool
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    static var spacing: CGFloat { 12 }
    static var inset: CGFloat { KeyPanelStyle.selectionInset + 10 }

    /// A row of buttons takes room around them; a row of captions
    /// alone stays as low as the captions.
    static func height(carriesControls: Bool) -> CGFloat {
        carriesControls ? 31 : 28
    }

    var body: some View {
        // Each side is one subview even where it draws nothing.
        JumpFooterMidline(spacing: Self.spacing) {
            ZStack { leading }
            footer
            ZStack { trailing }
        }
        .padding(.horizontal, Self.inset)
        .frame(height: Self.height(carriesControls: carriesControls))
    }
}

/// The Shortcuts side's active layer, where it is not the default.
struct JumpLayerLabel: View {
    @Environment(\.kiwiHubPaint) private var paint
    let name: String

    var body: some View {
        Text(name)
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(paint.selection.opacity(0.2))
            )
            .frame(maxWidth: 280, alignment: .leading)
    }
}
