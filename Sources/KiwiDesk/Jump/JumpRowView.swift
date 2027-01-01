import KiwiDeskCore
import SwiftUI

/// One Jump to window row (#1875 ▸ Rows): the app's icon, the
/// title with its match bold, and the trailing column — its Space,
/// the way here under ⇧ or ⌥, and its ⌘ number while ⌘ is held.
struct JumpRowView: View, Equatable {
    let drawn: JumpRowDrawn
    let onActivate: (JumpPick) -> Void
    /// The modifiers a click picks by: those held now, less any
    /// still held from the opener (`JumpModel.pickModifiers`).
    let pickModifiers: () -> NSEvent.ModifierFlags
    /// The pointer moved over this row.
    var onHover: () -> Void = {}
    var onHoverEnd: () -> Void = {}

    /// The drawn value alone: the closures read the model live
    /// through the row's index, so a skipped body keeps working ones.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.drawn == rhs.drawn
    }

    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion
    @Environment(\.kiwiHubPaint) private var paint

    /// The key panels' row (#2229 ▸ shared panel style): a
    /// `.body` line with room above and below.
    static let height: CGFloat = 34

    /// A row's digit as the held modifiers press it: ⌥⌘ swaps,
    /// ⇧⌘ moves here, ⌘ jumps.
    nonisolated static func digitChord(
        _ number: Int,
        _ shift: Bool,
        _ option: Bool
    ) -> String {
        if option { return "⌥⌘\(number)" }
        return shift ? "⇧⌘\(number)" : "⌘\(number)"
    }
    static let iconSize: CGFloat = 22
    /// The row's padding inside its selection.
    static let padding: CGFloat = 10
    static let spacing: CGFloat = 10
    /// The title's floor: below it a screen's name shortens
    /// instead (#2792).
    static let titleMinWidth: CGFloat = 120

    /// One selection ink in both modes, measured on each mode's fill.
    private var titleInk: AnyShapeStyle {
        if drawn.isSelected { return AnyShapeStyle(paint.selectionInk) }
        if drawn.isLifted, let ink = paint.hoverInk {
            return AnyShapeStyle(ink)
        }
        return AnyShapeStyle(.primary)
    }
    private var secondaryInk: AnyShapeStyle {
        drawn.isSelected
            ? AnyShapeStyle(paint.selectionInkSecondary)
            : AnyShapeStyle(.secondary)
    }

    var body: some View {
        Button {
            if let pick = JumpPick.of(pickModifiers()) {
                onActivate(pick)
            }
        } label: {
            content.kiwiHubRowInk(
                paint,
                selected: drawn.isSelected,
                lifted: drawn.isLifted
            )
        }
        .buttonStyle(.plain)
        // The panel's keys move the list and the field keeps the
        // focus; a row taking it drew a focus ring on row 1.
        .focusable(false)
        .accessibilityLabel(JumpRowText.spoken(drawn.match.entry))
        .accessibilityValue(drawn.stays ?? "")
        .accessibilityAddTraits(drawn.isSelected ? .isSelected : [])
        .modifier(
            MoveHereAction(entry: drawn.match.entry, run: onActivate)
        )
        .onContinuousHover { phase in
            if case .active = phase { onHover() } else { onHoverEnd() }
        }
    }

    private var content: some View {
        HStack(spacing: Self.spacing) {
            iconView
            Text(JumpTitle.attributed(drawn.match))
                .font(.body)
                .foregroundStyle(titleInk)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: Self.titleMinWidth, alignment: .leading)
            Spacer(minLength: 12)
            // The state mark stays put under ⇧, ⌥ and a refusal.
            HStack(spacing: 8) {
                JumpRowMarkGlyph(entry: drawn.match.entry)
                trailing
            }
            .font(.callout)
            .foregroundStyle(secondaryInk)
            .lineLimit(1)
            .layoutPriority(1)
            if let digit = drawn.digit {
                Text(verbatim: digit)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(secondaryInk)
                    .fixedSize()
                    .transition(.opacity)
            }
        }
        // The ⌘ slide: the digit takes its room and the Space
        // column moves left to give it (#1875 ▸ keys); ⇧'s way
        // here takes its room the same way, alone or with ⌘.
        .animation(
            reduceMotion ? nil : .easeOut(duration: 0.15),
            value: [
                drawn.digit != nil, drawn.route?.expanded == true,
                drawn.refusal != nil, drawn.namesNewWindow,
                drawn.stays != nil,
            ]
        )
        .padding(.horizontal, Self.padding)
        .frame(height: Self.height)
        .background(selection)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var iconView: some View {
        if let icon = drawn.icon {
            Image(nsImage: icon)
                .resizable()
                .frame(width: Self.iconSize, height: Self.iconSize)
        } else {
            Color.clear.frame(width: Self.iconSize, height: Self.iconSize)
        }
    }

    @ViewBuilder private var trailing: some View {
        let place = JumpRowText.place(
            of: drawn.match.entry,
            inMore: drawn.inMore
        )
        if let reason = drawn.refusal {
            JumpRefusalView(
                text: reason,
                pulsing: drawn.pulsing && !reduceMotion
            )
        } else if let stays = drawn.stays {
            Text(stays).fixedSize()
        } else if drawn.namesNewWindow {
            Text(JumpAppText.rowNewWindow).fixedSize()
        } else {
            route(place)
        }
    }

    @ViewBuilder
    private func route(_ place: JumpRowText.Place?) -> some View {
        // One view whichever route it draws, so ⌥ re-frames the
        // route in place rather than swapping the column.
        if let route = drawn.route {
            JumpWayHereView(
                source: place,
                here: route.here,
                expanded: route.expanded,
                frame: route.swaps
                    ? JumpRowText.waySwapFrame : JumpRowText.wayHereFrame
            )
        } else if let place {
            JumpPlaceView(place: place)
        }
    }

    @ViewBuilder private var selection: some View {
        if drawn.isSelected {
            RoundedRectangle(
                cornerRadius: KeyPanelStyle.selectionRadius,
                style: .continuous
            )
            .fill(paint.fill(paint.selection))
        } else if drawn.isLifted {
            RoundedRectangle(
                cornerRadius: KeyPanelStyle.selectionRadius,
                style: .continuous
            )
            .fill(paint.fill(paint.rowHover))
        }
    }
}

/// VoiceOver's Move Here and Swap Here on a window row, each left
/// off a row its pick would refuse (#2885) — a hidden app's row
/// offers neither, having no window to move or swap — and Open New
/// Window on every row (#3704).
private struct MoveHereAction: ViewModifier {
    let entry: JumpEntry
    let run: (JumpPick) -> Void

    func body(content: Content) -> some View {
        content
            .modifier(
                NamedAction(
                    name: L("jump.row.ax.move_here", "Move Here"),
                    offered: !entry.isHiddenApp && entry.moveBlock == nil
                ) { run(.moveHere) }
            )
            .modifier(
                NamedAction(
                    name: L("jump.row.ax.swap_here", "Swap Here"),
                    offered: entry.swapBlock == nil
                ) { run(.swapHere) }
            )
            .modifier(
                NamedAction(
                    name: JumpAppText.newWindowAction,
                    offered: JumpAppText.opensNewWindow(entry.pid)
                ) { run(.newWindow) }
            )
    }
}

/// One named VoiceOver action, present only where `offered`.
struct NamedAction: ViewModifier {
    let name: String
    var offered = true
    let run: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if offered {
            content.accessibilityAction(named: Text(name), run)
        } else {
            content
        }
    }
}
