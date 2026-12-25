import KiwiDeskCore
import SwiftUI

extension GestureListRow {
    /// The gesture pop-up (#3281; #4152 ▸ lane 5): the symbol and
    /// one short word, or the symbol alone where the card draws no
    /// words, over a menu whose items wear their glyphs and full
    /// names. The hover and VoiceOver give the full name, which a
    /// custom label would otherwise drop (gui-layout.md ▸ a name
    /// replaces the announcement).
    var gesturePicker: some View {
        Menu {
            gestureItems
        } label: {
            HStack(spacing: GestureListRow.columnGap) {
                GestureIcon(input: key.input)
                if columns.word != nil {
                    Text(GestureListWords.short(key.input))
                        .lineLimit(1)
                }
            }
            .padding(
                .trailing,
                GestureRowColumns.chevronGap + GestureRowColumns.chevrons
            )
            .overlay(alignment: .trailing) { GesturePopUpChevrons() }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .neutralMenuLabel()
        .menuIndicator(.hidden)
        .fixedSize()
        .gesturePopUpHover()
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
