import AppKit
import KiwiDeskCore

/// One Space or window to VoiceOver: a button that goes there.
final class SpaceOverviewElement: NSAccessibilityElement {
    var onPress: () -> Void = {}

    override func accessibilityPerformPress() -> Bool {
        onPress()
        return true
    }
}

extension SpaceOverviewView {
    override func isAccessibilityElement() -> Bool { false }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? {
        SpaceOverviewText.title
    }

    /// Built at each ask, so it says what the desk is now.
    override func accessibilityChildren() -> [Any]? {
        let geometry = column.geometry
        elements = column.spaces.enumerated().flatMap { index, space in
            [element(space, index, geometry)]
                + space.atRest.compactMap {
                    element($0, in: space, index, geometry)
                }
        }
        if !entry.isHidden {
            elements.append(
                element(SpaceOverviewText.showPreviews, entry.frame) {
                    [weak self] in self?.model.onPictures()
                }
            )
        }
        return elements
    }

    private func element(
        _ space: SpaceOverviewSpace,
        _ index: Int,
        _ geometry: SpaceOverviewGeometry
    ) -> SpaceOverviewElement {
        var words = SpaceOverviewText.name(of: space, in: model)
        if let area = column.areas[space.id].flatMap(DesktopsText.area) {
            words = "\(area), \(words)"
        }
        let id = space.id
        return element(words, geometry.rect(index)) { [weak self] in
            guard let self else { return }
            model.click(id, nil, of: column)
        }
    }

    private func element(
        _ window: SpaceOverviewSpace.Window,
        in space: SpaceOverviewSpace,
        _ index: Int,
        _ geometry: SpaceOverviewGeometry
    ) -> SpaceOverviewElement? {
        let frame =
            space.makesRoom ? window.frame : space.drawn[window.id]
        let rect =
            frame.map {
                geometry.cut($0, in: index, pan: space.pan.x)
            } ?? geometry.rect(index)
        let id = space.id
        let element = element(
            SpaceOverviewText.name(of: window.info, in: model),
            rect
        ) { [weak self] in
            guard let self else { return }
            model.click(id, window.id, of: column)
        }
        element.setAccessibilityCustomActions(
            actions(on: window, in: id)
        )
        return element
    }

    /// The keys' acts by name: a click jumps, or drops a carry.
    private func actions(
        on window: SpaceOverviewSpace.Window,
        in space: SpaceID
    ) -> [NSAccessibilityCustomAction] {
        func action(
            _ name: String,
            _ act: @escaping (SpaceOverviewModel) -> Void
        ) -> NSAccessibilityCustomAction {
            NSAccessibilityCustomAction(name: name) { [weak self] in
                guard let self, let index = column.index(of: space) else {
                    return false
                }
                model.aim(at: window.id, in: index, of: column)
                act(model)
                return true
            }
        }
        let isCarried = model.carry.contains(window.id)
        var actions: [NSAccessibilityCustomAction] = []
        if isCarried || window.info.block == nil {
            // By its id: one in a gap is put back where it is from.
            let id = window.id
            actions.append(
                NSAccessibilityCustomAction(
                    name: isCarried
                        ? SpaceOverviewText.putBackAct
                        : SpaceOverviewText.pickUpAct
                ) { [weak self] in
                    self?.model.togglePick(id)
                    return self != nil
                }
            )
        }
        if model.carry.isActive, !isCarried {
            actions.append(
                action(SpaceOverviewText.dropAct) { $0.dropCarry() }
            )
            if model.carry.ids.count == 1 {
                actions.append(
                    action(SpaceOverviewText.swapAct) { $0.swapCarry() }
                )
            }
        }
        return actions
    }

    private func element(
        _ label: String,
        _ rect: CGRect,
        press: @escaping () -> Void
    ) -> SpaceOverviewElement {
        let element = SpaceOverviewElement()
        element.setAccessibilityRole(.button)
        element.setAccessibilityLabel(label)
        element.setAccessibilityParent(self)
        element.setAccessibilityFrameInParentSpace(
            CGRect(
                x: rect.minX,
                y: bounds.height - rect.maxY,
                width: rect.width,
                height: rect.height
            )
        )
        element.onPress = press
        return element
    }
}
