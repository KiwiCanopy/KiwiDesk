import AppKit
import Foundation

/// Persists the scrolling layout's viewport rest across retiles
/// (#66), split out of `KiwiCore` for file size.
///
/// `ScrollingLayout` is a pure function of `(windows, context)`,
/// and `context.scrollRest` is where it reads "where the
/// viewport was last." Something has to close that loop by
/// writing the rest the layout just chose back onto the
/// space — otherwise every retile would see `nil` and the
/// scroll-into-view minimal-pan behavior (the #66 fix) would
/// never engage. `KiwiCore` is the natural owner: it already
/// mutates `Space` fields for every other command (stack
/// weights, focus), and `TilingEngine` stays read-only over
/// state, applying frames without touching it.
extension KiwiCore {
    /// Re-derives and stores the scrolling viewport rest for
    /// the active space, if it is in scrolling mode. Called after
    /// every retile so the next focus move has an accurate
    /// "previous offset" to scroll minimally from — and so
    /// `follow` can tell that move from a row that shifted
    /// underneath an unchanged focus (#966), which is what the
    /// rest's recorded slot answers. Reads the same
    /// `layoutInput` the retile's frames came from, so the
    /// stored rest always matches what was materialized. An
    /// emptied space keeps its last rest — harmless: `follow`
    /// re-clamps against the live row, and a fixed anchor holds
    /// it only as far as the row stays on screen until the next
    /// tiled focus recomputes it (#1388).
    func persistScrollRest() {
        // The fingers' offset is no rest (#4515).
        guard tiler.rowPan == nil,
            let input = tiler.layoutInput(state: state),
            input.space.mode == .scrolling,
            !input.tiled.isEmpty
        else { return }
        let rest = ScrollingLayout.viewportRest(
            for: input.tiled,
            in: input.context
        )
        state.workspaces.withSpace(input.space.id) {
            $0.scrollRest = rest
        }
    }
}
