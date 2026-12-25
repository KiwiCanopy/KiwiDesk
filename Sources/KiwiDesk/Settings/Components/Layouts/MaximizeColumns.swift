import KiwiDeskCore
import SwiftUI

/// The Maximize table's columns (#3255, #4152 ▸ lane 7): From is as
/// wide as its widest pop-up in any row and ends at the card's edge,
/// and the two shares split the rest. The headings and every block
/// frame their cells through `maximizeColumn`, so they line up. A
/// menu pop-up draws at its widest item whatever frame it gets.
struct MaximizeFromWidth: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The widths and gaps both the headings and the blocks draw with.
enum MaximizeTable {
    /// Between two columns.
    static let spacing: CGFloat = 12
    /// Between a block's name and its pop-ups.
    static let line: CGFloat = 4
    /// Between two shapes.
    static let block: CGFloat = 14
}

extension View {
    /// Frames this cell as `key`'s column; `from` is the measured
    /// From width, 0 before the first measure.
    func maximizeColumn(_ key: SettingKey, from: CGFloat) -> some View {
        let isFrom = key == .behaviour(.maximizeAnchor)
        return frame(
            width: isFrom && from > 0 ? from : nil,
            alignment: .leading
        )
        .frame(maxWidth: isFrom ? nil : .infinity, alignment: .leading)
    }

    /// Reports a From pop-up's own width.
    @ViewBuilder
    func measuresFrom(_ key: SettingKey) -> some View {
        if key == .behaviour(.maximizeAnchor) {
            background {
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: MaximizeFromWidth.self,
                        value: proxy.size.width
                    )
                }
            }
        } else {
            self
        }
    }
}
