import AppKit
import KiwiDeskCore
import SwiftUI

/// What an item's row draws, compared to skip its body (#4016).
struct ClipboardRowDrawn: Equatable {
    let id: UUID
    let kind: ClipboardKind
    let title: AttributedString
    let detail: String?
    let icon: NSImage?
    let thumbnail: NSImage?
    let date: String
    let fullDate: String
    let digit: String?
    let isFavorite: Bool
    let offersPlain: Bool
    let isSelected: Bool
    let isLifted: Bool
    let spoken: String
}

/// One copied item (#4167): the source app's icon, one line of it,
/// its date, its ⌘ number and the kiwi slice, whose slot is always
/// there so it never moves under the pointer.
struct ClipboardRowView: View, Equatable {
    let drawn: ClipboardRowDrawn
    let onClick: () -> Void
    let onPress: (ClipboardPress) -> Void
    let onFavorite: () -> Void
    let onDelete: () -> Void
    let onHover: () -> Void
    let onHoverEnd: () -> Void

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.drawn == rhs.drawn
    }

    @Environment(\.kiwiHubPaint) private var paint

    static let imageHeight: CGFloat = 56
    static let thumbnail = CGSize(width: 120, height: 46)
    static let sliceSlot: CGFloat = 24

    static func height(_ kind: ClipboardKind) -> CGFloat {
        kind == .image ? imageHeight : JumpRowView.height
    }

    private var ink: AnyShapeStyle {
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
        ZStack(alignment: .trailing) {
            row
            slice.padding(.trailing, JumpRowView.padding - 4)
        }
        .kiwiHubRowInk(
            paint,
            selected: drawn.isSelected,
            lifted: drawn.isLifted
        )
        .onContinuousHover { phase in
            if case .active = phase { onHover() } else { onHoverEnd() }
        }
    }

    private var row: some View {
        Button(action: onClick) { content }
            .buttonStyle(.plain)
            .focusable(false)
            .help(drawn.fullDate)
            .accessibilityLabel(drawn.spoken)
            .accessibilityAddTraits(drawn.isSelected ? .isSelected : [])
            .modifier(
                NamedAction(
                    name: ClipboardText.actPlain,
                    offered: drawn.offersPlain
                ) { onPress(ClipboardPress(plain: true)) }
            )
            .modifier(
                NamedAction(name: ClipboardText.actCopy) {
                    onPress(ClipboardPress(copies: true))
                }
            )
            .modifier(
                NamedAction(
                    name: ClipboardText.actFavorite(drawn.isFavorite),
                    run: onFavorite
                )
            )
            .modifier(
                NamedAction(name: ClipboardText.actDelete, run: onDelete)
            )
    }

    private var content: some View {
        HStack(spacing: JumpRowView.spacing) {
            icon.frame(
                width: JumpRowView.iconSize,
                height: JumpRowView.iconSize
            )
            symbolOrThumbnail
            Text(drawn.title)
                .font(.body)
                .foregroundStyle(ink)
                .lineLimit(1)
                .truncationMode(drawn.kind == .files ? .middle : .tail)
            if let detail = drawn.detail {
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(secondaryInk)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 12)
            Text(drawn.date)
                .font(.callout.monospacedDigit())
                .foregroundStyle(secondaryInk)
                .fixedSize()
            if let digit = drawn.digit {
                Text(verbatim: digit)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(secondaryInk)
                    .fixedSize()
            }
        }
        .padding(.leading, JumpRowView.padding)
        .padding(.trailing, JumpRowView.padding + Self.sliceSlot)
        .frame(height: Self.height(drawn.kind))
        .background(ground)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var icon: some View {
        if let icon = drawn.icon {
            Image(nsImage: icon).resizable()
        } else {
            Image(systemName: "clipboard").foregroundStyle(secondaryInk)
        }
    }

    @ViewBuilder private var symbolOrThumbnail: some View {
        switch drawn.kind {
        case .text: EmptyView()
        case .files:
            Image(systemName: drawn.detail == nil ? "doc.on.doc" : "doc")
                .foregroundStyle(secondaryInk)
        case .image:
            if let image = drawn.thumbnail {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(edge)
                    .overlay(edge.strokeBorder(.separator))
                    .frame(
                        maxWidth: Self.thumbnail.width,
                        maxHeight: Self.thumbnail.height
                    )
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private var edge: RoundedRectangle {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
    }

    /// Hidden from VoiceOver, whose row has the act by name.
    private var slice: some View {
        Button(action: onFavorite) {
            KiwiSliceMark(isFavorite: drawn.isFavorite, ghost: secondaryInk)
                .opacity(showsSlice ? 1 : 0)
                .frame(width: Self.sliceSlot, height: JumpRowView.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(ClipboardText.actFavorite(drawn.isFavorite))
        .accessibilityHidden(true)
    }

    private var showsSlice: Bool {
        drawn.isFavorite || drawn.isSelected || drawn.isLifted
    }

    @ViewBuilder private var ground: some View {
        let shape = RoundedRectangle(
            cornerRadius: KeyPanelStyle.selectionRadius,
            style: .continuous
        )
        if drawn.isSelected {
            shape.fill(paint.fill(paint.selection))
        } else if drawn.isLifted {
            shape.fill(paint.fill(paint.rowHover))
        }
    }
}
