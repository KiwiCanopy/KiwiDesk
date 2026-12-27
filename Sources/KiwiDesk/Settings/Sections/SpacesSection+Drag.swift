import KiwiDeskCore
import SwiftUI

/// The Spaces list's reorder (`SpaceReorder`, #68).
extension SpacesSection {
    /// Ordered space list for rendering during drag (#299).
    var displayedSpaces: [SpaceID] {
        reorder.displayed(model.config.spaces)
    }

    func dragHandle(_ space: SpaceID) -> some View {
        SpaceDragHandle(
            model: model,
            reorder: reorder,
            space: space,
            // Before the first retarget reads the open row's frame
            // (`closeForDrag`), and before the drag takes its order: a
            // pending rename landing later would leave it stale.
            onLift: {
                guard model.nav.openSpace != nil else { return }
                model.commitFocusedField()
                reorder.pause()
            }
        )
    }
}
