import SwiftUI

extension KeyRecorderField {
    /// Fixed width for trailing action icon slots (#264).
    nonisolated static let iconSlotWidth: CGFloat = 20
    /// The chord label's least width, so recorders line up; a
    /// sided chord fits it in every catalog
    /// (`ChordGlyphsWidthTests`).
    nonisolated static let labelMinWidth: CGFloat = 110

    /// The empty field's footprint, drawn hidden, so a row in a
    /// shortcut list that holds no recorder lines its trailing
    /// controls up with the rows that do (#1655). Built from the
    /// field's own slots and button metrics, the Sides slot
    /// included while sides are told apart (#2614).
    static var footprint: some View { RecorderFootprint() }

    /// The record button's well, its width included; the footprint
    /// draws it hidden, so a setting row lines up (#3160). The tint
    /// and chrome a caller adds paint and leave the width alone.
    /// `width` fixes the whole well, its label cut at the tail.
    static func recordWell(
        _ label: String,
        width: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(verbatim: label)
                .lineLimit(width == nil ? nil : 1)
                .frame(minWidth: width == nil ? labelMinWidth : 0)
                .frame(maxWidth: width == nil ? nil : .infinity)
                .monospaced()
        }
        .buttonStyle(.bordered)
        .controlSize(.regular)
        .frame(width: width)
        // A tight row squeezes the name, never the well, or the keys
        // leave their column (#4152); only a chord that did not
        // parse, shown raw, may be too long for that.
        .fixedSize(
            horizontal: width == nil && label.count <= rawLength,
            vertical: false
        )
    }

    /// Longer than any drawn chord or prompt.
    private static let rawLength = 24

    /// Fixed-width slot reserving space across icon states (#264).
    func iconSlot<Content: View>(
        @ViewBuilder _ content: () -> Content
    ) -> some View {
        Color.clear
            .frame(width: Self.iconSlotWidth)
            .overlay { content() }
    }
}

/// The footprint as a view, so it reads `\.recorderSides` as the
/// field does.
private struct RecorderFootprint: View {
    @Environment(\.recorderSides) private var recorderSides

    var body: some View {
        // Read here: the guard's closure is Sendable.
        let shift = recorderSides == nil ? 0 : lead / 2
        HStack(spacing: 6) {
            slot
            if recorderSides != nil { slot }
            KeyRecorderField.recordWell(" ") {}
            slot
        }
        .hidden()
        .accessibilityHidden(true)
        // Its centre stays the well's, which an overlay on the
        // footprint centres on, the Sides slot leading it or not.
        .alignmentGuide(HorizontalAlignment.center) { size in
            size.width / 2 + shift
        }
    }

    /// The Sides slot and the gap after it.
    private var lead: CGFloat { KeyRecorderField.iconSlotWidth + 6 }

    private var slot: some View {
        Color.clear.frame(width: KeyRecorderField.iconSlotWidth)
    }
}
