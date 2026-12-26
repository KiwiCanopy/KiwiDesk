import KiwiDeskCore
import SwiftUI

/// The Space lists' reorder (#68): the Spaces page's rows and
/// Simple's cards (#2777).
typealias SpaceReorder = ListReorder<SpaceID>

extension ListReorder where ID == SpaceID {
    func commit(to model: SettingsModel) {
        commit(model.config.spaces) { model.config.spaces = $0 }
    }

    func abandon(to model: SettingsModel) {
        abandon(model.config.spaces) { model.config.spaces = $0 }
    }
}

/// A Space row's drag handle.
struct SpaceDragHandle: View {
    let model: SettingsModel
    let reorder: SpaceReorder
    let space: SpaceID
    var onLift: () -> Void = {}

    var body: some View {
        ReorderHandle(
            reorder: reorder,
            id: space,
            order: { model.config.spaces },
            write: { model.config.spaces = $0 },
            onLift: onLift
        )
    }
}
