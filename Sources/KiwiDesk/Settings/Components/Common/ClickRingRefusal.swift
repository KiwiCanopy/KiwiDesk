import SwiftUI

/// Refuses keyboard focus a click gave a focusable CONTAINER itself,
/// at once or through a popover it opened, which hands focus back only
/// after it has closed (#4427, `FocusSource`).
/// It stands inside the container, before its `.focusable()`: there
/// `isFocused` answers for the container alone, while the container's
/// own `.focused($x)` is already true with focus on something inside
/// it and so never changes when a click moves that focus outward.
struct ClickRingRefusal: View {
    /// Whether the focus change now landing came from a click.
    /// `isFocused` alone keeps a clicked field's caret (#1279).
    var isClick: @MainActor () -> Bool = {
        FocusSource.shared.refusesContainer
            || ClickBornFocus.isClickBorn(focusMayBeADescendant: true)
    }
    /// Drops the container's focus.
    let refuse: () -> Void
    @Environment(\.isFocused) private var isFocused
    /// `isFocused`, for the turn after: a closure's own reading stays
    /// at the turn it was made in.
    @State private var isHeld = false

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .onChange(of: isFocused, initial: true) { _, now in
                isHeld = now
                guard Self.refuses(focused: now, isClick: isClick)
                else { return }
                refuse()
                // Handed focus by a closing popover, the container's
                // binding reads false until the next turn, and the
                // write above changes nothing.
                DispatchQueue.main.async { if isHeld { refuse() } }
            }
    }

    /// Whether the container drops the focus it just reported:
    /// `focused` is the container's own, false while something inside
    /// it holds the focus.
    static func refuses(focused: Bool, isClick: () -> Bool) -> Bool {
        focused && isClick()
    }
}
