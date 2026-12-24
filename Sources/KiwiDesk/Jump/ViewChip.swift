import KiwiDeskCore
import SwiftUI

/// One item on the View side's Profile or KiwiVision line (#2309),
/// or a lineup on the Desktop overview's strip (#4229):
/// its name, semibold behind a filled check circle where it is
/// current (#3210) — both in the chip's own ink, never the accent,
/// and every name holding its semibold width so the line never
/// shifts — its shortcut and, greyed,
/// why it cannot be applied. Its ⌘ number shows in a slot every
/// chip reserves, so holding ⌘ never reflows the line; at rest the
/// name sits centred in the same width (ruling 5).
struct ViewChip: View {
    @Environment(\.kiwiHubPaint) private var paint
    let face: Face
    let number: Int?
    let isSelected: Bool
    /// The pointer lifts this chip, grey (#2365).
    let isLifted: Bool
    let isDimmed: Bool
    let showsNumber: Bool
    let onActivate: () -> Void
    let onHover: () -> Void
    let onHoverEnd: () -> Void

    /// What a chip says of its face.
    struct Face {
        let name: String
        var isCurrent = false
        /// A create chip leads with a plus (#2359 ruling 2).
        var isCreate = false
        var isApplicable = true
        /// A temporary lineup's hourglass, after its name (#4234).
        var isTemporary = false
        var chord: String?
        var refusal: String?
        let spoken: String
        let hint: String
    }

    /// The number slot, wide enough for "⌘9" at the chip's size.
    static let slot: CGFloat = 22
    static let font = Font.system(size: 12)

    var body: some View {
        Button(action: onActivate) {
            content.kiwiHubRowInk(
                paint,
                selected: isSelected,
                lifted: isLifted
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(face.spoken)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(face.hint)
        .onContinuousHover { phase in
            if case .active = phase { onHover() } else { onHoverEnd() }
        }
    }

    private var badgeShown: Bool { showsNumber && number != nil }

    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(verbatim: number.map { "⌘\($0)" } ?? "")
                .font(.system(size: 11).monospacedDigit())
                // One line even in the half slot it rests in, or
                // the hidden number wraps and pads the chip.
                .lineLimit(1)
                .foregroundStyle(secondaryInk)
                .opacity(badgeShown ? 1 : 0)
                .frame(
                    width: badgeShown ? Self.slot : Self.slot / 2,
                    alignment: .leading
                )
                .accessibilityHidden(true)
            label
            // Zero height: a bare `Color` takes all the height it is
            // offered and sinks the baseline-aligned name with it.
            Color.clear.frame(width: badgeShown ? 0 : Self.slot / 2, height: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(ground)
        .opacity(isDimmed ? 0.35 : 1)
        .contentShape(Capsule())
    }

    private var label: some View {
        HStack(spacing: 4) {
            if face.isCurrent {
                Image(systemName: "checkmark.circle.fill")
            }
            // A create chip leads with an unfilled plus; its label
            // is its name (#2359 ruling 2).
            if face.isCreate {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .accessibilityHidden(true)
            }
            name
            if face.isTemporary {
                // The Space Bar's marker symbol (#1790).
                Image(systemName: "hourglass")
                    .font(.caption2)
                    .accessibilityHidden(true)
            }
            if let chord = face.chord {
                Text(chord).foregroundStyle(secondaryInk)
            }
            if let refusal = face.refusal {
                Text(refusal).foregroundStyle(secondaryInk)
            }
        }
        .font(Self.font)
        .foregroundStyle(ink)
        .fixedSize()
    }

    /// The name in its weight, over the room its semibold takes.
    private var name: some View {
        Text(face.name)
            .fontWeight(.semibold)
            .hidden()
            .overlay {
                Text(face.name)
                    .fontWeight(face.isCurrent ? .semibold : .regular)
                    .lineLimit(1)
            }
            .lineLimit(1)
    }

    private var ink: AnyShapeStyle {
        if isSelected { return AnyShapeStyle(paint.selectionInk) }
        if isLifted, face.isApplicable, let ink = paint.hoverInk {
            return AnyShapeStyle(ink)
        }
        return face.isApplicable
            ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary)
    }

    private var secondaryInk: AnyShapeStyle {
        isSelected
            ? AnyShapeStyle(paint.selectionInkSecondary)
            : AnyShapeStyle(.secondary)
    }

    @ViewBuilder private var ground: some View {
        if isSelected {
            Capsule().fill(paint.fill(paint.selection))
        } else {
            Capsule()
                .fill(
                    isLifted
                        ? paint.fill(paint.chipHover) : AnyShapeStyle(.clear)
                )
                .overlay(Capsule().strokeBorder(.separator))
        }
    }
}

extension ViewChip.Face {
    /// A View side item's face. `visionOff` is whether the KiwiVision
    /// line shows nothing on, which its spoken title says (#2103
    /// ruling 56).
    @MainActor
    init(
        _ item: ViewPickList.Item,
        on line: ViewPickList.Line,
        number: Int?,
        visionOff: Bool = false
    ) {
        self.init(
            name: item.name,
            isCurrent: item.isCurrent,
            isCreate: item.pick.isCreate,
            isApplicable: item.isApplicable,
            chord: item.chord,
            refusal: item.refusal,
            spoken: ViewPickText.spoken(
                item,
                on: line,
                visionOff: visionOff
            ),
            hint: ViewPickText.hint(for: item, number: number)
        )
    }
}
