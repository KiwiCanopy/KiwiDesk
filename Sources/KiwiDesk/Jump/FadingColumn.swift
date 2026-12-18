import SwiftUI

/// A KiwiHub list that scrolls down: a `FadingScroll` that scrolls
/// the selected item clear of the fade by revealing the item past
/// it in the direction of travel, which fills the fade instead
/// (#3164; the ui-designer's call, delegated by the owner
/// 2026-11-11). The Windows list, the Desktops side's screen rows
/// and each Desktop's Space lines take it.
struct FadingColumn<Selected: Hashable, Content: View>: View {
    /// The selected item's id, where it is in this list.
    let selected: Selected?
    /// Every item's id, in order.
    let ids: [Selected]
    /// The margin above the first item and below the last.
    var inset: CGFloat = 0
    @ViewBuilder let content: Content

    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            FadingScroll(inset: inset) { content }
                .onAppear { reveal(proxy, from: nil, animated: false) }
                .onChange(of: selected) { old, _ in
                    reveal(proxy, from: old, animated: true)
                }
        }
    }

    private func reveal(
        _ proxy: ScrollViewProxy,
        from old: Selected?,
        animated: Bool
    ) {
        guard let target = Self.target(from: old, to: selected, in: ids)
        else { return }
        withAnimation(
            animated && !reduceMotion ? .easeOut(duration: 0.15) : nil
        ) {
            proxy.scrollTo(target)
        }
    }

    /// What a reveal scrolls to: the item past `new` in the
    /// direction it moved from `old` (down when it did not move), or
    /// `new` itself at an end.
    nonisolated static func target(
        from old: Selected?,
        to new: Selected?,
        in ids: [Selected]
    ) -> Selected? {
        guard let new, let index = ids.firstIndex(of: new) else {
            return new
        }
        let before = old.flatMap { ids.firstIndex(of: $0) }
        let step = before.map { $0 > index ? -1 : 1 } ?? 1
        let next = index + step
        return ids.indices.contains(next) ? ids[next] : new
    }
}
