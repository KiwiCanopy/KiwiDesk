import SwiftUI

/// Refuses keyboard focus a click gave a focusable CONTAINER itself.
/// It stands inside the container, before its `.focusable()`: there
/// `isFocused` answers for the container alone, while the container's
/// own `.focused($x)` is already true with focus on something inside
/// it and so never changes when a click moves that focus outward.
struct ClickRingRefusal: View {
    /// Whether the focus change now landing came from a click. The
    /// text-editing exemption stays under `isFocused`'s own answer:
    /// a wrong refusal takes the caret from a clicked field (#1279).
    var isClick: @MainActor () -> Bool = {
        ClickBornFocus.isClickBorn(focusMayBeADescendant: true)
    }
    /// Drops the container's focus.
    let refuse: () -> Void
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .onChange(of: isFocused, initial: true) { _, now in
                if Self.refuses(focused: now, isClick: isClick) { refuse() }
            }
    }

    /// Whether the container drops the focus it just reported:
    /// `focused` is the container's own, false while something inside
    /// it holds the focus.
    static func refuses(focused: Bool, isClick: () -> Bool) -> Bool {
        focused && isClick()
    }
}
