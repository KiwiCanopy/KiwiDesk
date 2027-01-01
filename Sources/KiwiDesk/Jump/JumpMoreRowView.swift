import AppKit
import KiwiDeskCore
import SwiftUI

/// What the line of More windows draws, and all it compares (#4016).
struct JumpMoreRowDrawn: Equatable {
    let count: Int
    let isOpen: Bool
    let isSelected: Bool
    var isLifted = false
}

/// The line that opens and closes More windows (#4539): a chevron in
/// the icons' column, the section's name as a header draws it, and its
/// count. It keeps a row's height, fill and hover, being one the keys
/// reach.
struct JumpMoreRowView: View, Equatable {
    let drawn: JumpMoreRowDrawn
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

    private var ink: AnyShapeStyle {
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
        .accessibilityLabel(JumpMoreText.label(drawn.count))
        .accessibilityValue(JumpMoreText.state(open: drawn.isOpen))
        .accessibilityAddTraits(
            drawn.isSelected ? [.isHeader, .isSelected] : .isHeader
        )
        .onContinuousHover { phase in
            if case .active = phase { onHover() } else { onHoverEnd() }
        }
    }

    private var content: some View {
        HStack(spacing: JumpRowView.spacing) {
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .rotationEffect(.degrees(drawn.isOpen ? 90 : 0))
                .animation(
                    reduceMotion ? nil : .easeOut(duration: 0.15),
                    value: drawn.isOpen
                )
                .frame(width: JumpRowView.iconSize)
            Text(JumpMoreText.header)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 12)
            Text(verbatim: "\(drawn.count)")
                .font(.callout.monospacedDigit())
        }
        .foregroundStyle(ink)
        .padding(.horizontal, JumpRowView.padding)
        .frame(height: JumpRowView.height)
        .background(selection)
        .contentShape(Rectangle())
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
