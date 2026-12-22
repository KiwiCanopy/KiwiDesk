import KiwiDeskCore
import SwiftUI

extension GestureListRow {
    /// The gesture pop-up (#3281, owner ruling B): a text-only face
    /// with the pop-up's chevrons, the row's icon column carrying the
    /// glyph, over a menu whose items wear their glyphs under
    /// headings. VoiceOver names it and speaks its value, which a
    /// custom label would otherwise drop (gui-layout.md ▸ a name replaces
    /// the announcement).
    var gesturePicker: some View {
        Menu {
            gestureItems
        } label: {
            HStack(spacing: 6) {
                // As wide as its own name, giving way at its tail
                // where the keys need the line (#4152 ▸ 2b, #3425).
                Text(GestureListWords.input(key.input))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
        }
        .menuStyle(.button)
        .neutralMenuLabel()
        .menuIndicator(.hidden)
        .fixedSize(horizontal: false, vertical: true)
        .help(GestureListWords.input(key.input))
        .accessibilityLabel(GestureListWords.gesture)
        .accessibilityValue(GestureListWords.input(key.input))
    }

    /// The menu's items: one inline picker, so the current gesture
    /// is checked; a group with nothing offered draws no heading.
    private var gestureItems: some View {
        Picker(
            GestureListWords.gesture,
            selection: Binding(
                get: { key.input },
                set: { input in rekeyInput(to: input) }
            )
        ) {
            ForEach(GestureListWords.groups(of: offered), id: \.title) {
                group in
                Section(group.title) {
                    ForEach(group.inputs, id: \.self) { input in
                        Label {
                            Text(GestureListWords.input(input))
                        } icon: {
                            GlyphImage(GestureListWords.symbol(input))
                        }
                        .tag(input)
                    }
                }
            }
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }
}
