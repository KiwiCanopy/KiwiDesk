import KiwiDeskCore
import SwiftUI

extension GestureListCard {
    /// The card's fit, from the rows it holds now.
    var fit: GestureRowFit {
        Self.fit(
            entries.map(\.key),
            on: device,
            in: model,
            catalog: catalog
        )
    }

    static func fit(
        _ keys: [GestureKey],
        on device: GestureInput.Device,
        in model: SettingsModel,
        catalog: SequenceActionCatalog
    ) -> GestureRowFit {
        GestureRowFit(
            names: Set(keys.map(\.input))
                .flatMap(GestureActionFaces.names),
            faces: keys.flatMap {
                GestureActionFaces(
                    key: $0,
                    action: model.gestureAction($0),
                    catalog: catalog
                ).all
            },
            catalog: catalog,
            reach: reachWidth(keys, on: device, in: model)
        )
    }

    /// The scroll settings `device`'s card draws with a profile
    /// button of their own, Natural scrolling first.
    static func scrollFields(
        on device: GestureInput.Device
    ) -> [ScrollGestureField] {
        device == .mouse ? [.naturalMouse] : [.naturalTrackpad, .longSwipes]
    }

    /// The profile button's column: wider while a row wears its ⚠.
    private static func reachWidth(
        _ keys: [GestureKey],
        on device: GestureInput.Device,
        in model: SettingsModel
    ) -> CGFloat {
        guard model.offersReachColumn else { return 0 }
        let readings =
            keys.map { model.gestureReach(model.gestureReachKey($0)) }
            + scrollFields(on: device).map { model.scrollReach($0.rawValue) }
        let warned = readings.contains {
            $0.flatMap(RuleReachWords.differing) != nil
        }
        return warned
            ? GestureRowColumns.reachWarned : GestureRowColumns.reachIcon
    }
}
