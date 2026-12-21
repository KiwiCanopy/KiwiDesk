import KiwiDeskCore
import SwiftUI

/// What one Applications row draws, and all it compares (#4016).
struct JumpAppRowDrawn: Equatable {
    let match: JumpAppMatch
    let icon: NSImage?
    let isSelected: Bool
    var isLifted = false
    /// The digit chord shown while ⌘ is held, nil otherwise.
    var digit: String?
    /// ⌘↩ acts on this row now: its label names it
    /// (`JumpModel.namesNewWindow`, #3769).
    var namesNewWindow = false
    /// The reason a refused open showed on this row, nil otherwise.
    var refusal: String?
    var pulsing = false
    /// The app is still there after ⌘Q (#3951).
    var stays: String?
}

/// One Applications row (#3704): the app's icon, its name with the
/// match bold, "Launch" or "Reopen" on the right, and its
/// ⌘ number while ⌘ is held. It draws the window row's metrics, fill
/// and hover, so the two sections read as one list.
struct JumpAppRowView: View, Equatable {
    let drawn: JumpAppRowDrawn
    let onActivate: (JumpPick) -> Void
    let pickModifiers: () -> NSEvent.ModifierFlags
    var onHover: () -> Void = {}
    var onHoverEnd: () -> Void = {}

    /// The drawn value alone, as `JumpRowView`'s.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.drawn == rhs.drawn
    }

    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion
    @Environment(\.kiwiHubPaint) private var paint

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
            if let pick = JumpPick.of(pickModifiers()) { onActivate(pick) }
        } label: {
            content.kiwiHubRowInk(
                paint,
                selected: drawn.isSelected,
                lifted: drawn.isLifted
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(JumpAppText.spoken(drawn.match.app))
        .accessibilityValue(drawn.stays ?? "")
        .accessibilityAddTraits(drawn.isSelected ? .isSelected : [])
        .accessibilityAction(named: Text(JumpAppText.newWindowAction)) {
            onActivate(.newWindow)
        }
        .onContinuousHover { phase in
            if case .active = phase { onHover() } else { onHoverEnd() }
        }
    }

    private var content: some View {
        HStack(spacing: JumpRowView.spacing) {
            Group {
                if let icon = drawn.icon {
                    Image(nsImage: icon).resizable()
                } else {
                    Color.clear
                }
            }
            .frame(width: JumpRowView.iconSize, height: JumpRowView.iconSize)
            Text(JumpTitle.marked(drawn.match.app.name, drawn.match.range))
                .font(.body)
                .foregroundStyle(titleInk)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(
                    minWidth: JumpRowView.titleMinWidth,
                    alignment: .leading
                )
            Spacer(minLength: 12)
            trailing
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
        .animation(
            reduceMotion ? nil : .easeOut(duration: 0.15),
            value: [drawn.digit != nil, drawn.namesNewWindow]
        )
        .padding(.horizontal, JumpRowView.padding)
        .frame(height: JumpRowView.height)
        .background(selection)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var trailing: some View {
        if let refusal = drawn.refusal {
            JumpRefusalView(
                text: refusal,
                pulsing: drawn.pulsing && !reduceMotion
            )
        } else {
            Text(
                drawn.stays
                    ?? (drawn.namesNewWindow
                        ? JumpAppText.rowNewWindow
                        : JumpAppText.state(drawn.match.app))
            )
            .fixedSize()
        }
    }

    @ViewBuilder private var selection: some View {
        if drawn.isSelected || drawn.isLifted {
            RoundedRectangle(
                cornerRadius: KeyPanelStyle.selectionRadius,
                style: .continuous
            )
            .fill(
                paint.fill(drawn.isSelected ? paint.selection : paint.rowHover)
            )
        }
    }
}
