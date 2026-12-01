import AppKit
import KiwiDeskCore
import SwiftUI

extension JumpFooter {
    /// What each kept slot of a Windows line draws: its words, or
    /// its keycap where `level` collapses it and `held` does not
    /// word it.
    func windowsDrawn(
        held: NSEvent.ModifierFlags,
        level: Int,
        shown: Int? = nil
    ) -> [String] {
        windowsDrawnSlots(held: held, level: level, shown: shown)
            .map(\.text)
    }

    /// `windowsDrawn` with each text's slot index. A collapsed ⌘↩
    /// beside collapsed digits draws nothing: their one ⌘ keycap
    /// stands for both (#3769).
    func windowsDrawnSlots(
        held: NSEvent.ModifierFlags,
        level: Int,
        shown: Int? = nil
    ) -> [(index: Int, text: String)] {
        let all = windowsSlots(held: held)
        let collapsed = Set(
            Self.collapseOrder.prefix(level).joined().map(\.rawValue)
        )
        func keycap(_ index: Int) -> Bool {
            collapsed.contains(index) && !all[index].held
        }
        let digits = WindowsHint.digits.rawValue
        let newWindow = WindowsHint.newWindow.rawValue
        return Self.kept(all, shown: shown).compactMap { index in
            if index == newWindow, keycap(index), keycap(digits) {
                return nil
            }
            let slot = all[index]
            let text = keycap(index) ? slot.keycap ?? slot.text : slot.text
            return (index, text)
        }
    }
}

/// A modifier hint collapsed to its key (#3249): the glyph in a
/// hairline key outline, in the footer's ink.
struct JumpKeycap: View {
    let glyph: String

    var body: some View {
        Text(verbatim: glyph)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(.tertiary, lineWidth: 1)
            )
    }
}
