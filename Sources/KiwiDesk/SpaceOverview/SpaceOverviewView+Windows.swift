import AppKit
import KiwiDeskCore

/// The windows: their pictures, or panels with their icons and titles
/// where macOS allows no pictures.
extension SpaceOverviewView {
    func radius(_ geometry: SpaceOverviewGeometry) -> CGFloat {
        GeometryUtils.systemWindowCornerRadius * geometry.drawnScale
    }

    func drawWindows(_ geometry: SpaceOverviewGeometry) {
        var order: [CALayer] = []
        var flying: [CALayer] = []
        var alive = Set<WindowID>()
        for (index, space) in column.spaces.enumerated() {
            for (place, window) in space.windows.enumerated() {
                guard let frame = space.drawn[window.id] else { continue }
                let rect = geometry.rect(frame, in: index, pan: space.pan.x)
                if window.id == model.lift?.window {
                    slot.frame = rect
                    slot.cornerRadius = radius(geometry)
                    slot.borderColor = paint.edge
                    slot.backgroundColor = paint.ground.copy(alpha: 0.6)
                    order.append(slot)
                    continue
                }
                guard rect.intersects(bounds) else { continue }
                alive.insert(window.id)
                let layer = layer(of: window.id)
                draw(
                    window,
                    layer,
                    rect,
                    radius(geometry),
                    room: room(of: place, in: space, index, geometry),
                    geometry: geometry
                )
                layer.box.opacity = Float(space.grow.x)
                guard window.id != space.flying else {
                    flying.append(layer.box)
                    continue
                }
                layer.clip(to: geometry.rect(index))
                order.append(layer.box)
            }
        }
        if let lifted = model.lift?.window { alive.insert(lifted) }
        for (id, layer) in windowLayers where !alive.contains(id) {
            layer.box.removeFromSuperlayer()
            windowLayers[id] = nil
        }
        order = placeRings(in: order + flying, geometry)
        let same =
            windows.sublayers?.elementsEqual(order) { $0 === $1 } ?? false
        if !same { windows.sublayers = order }
    }

    /// Where a panel's icon and title may stand: what its Space, the
    /// screen's sides, the windows in front and the counts leave of it,
    /// all at rest and from the Space's top left, so nothing jumps
    /// while a window, a row or the stack slides on its own. Under the
    /// fingers a row's rest goes with them.
    func room(
        of place: Int,
        in space: SpaceOverviewSpace,
        _ index: Int,
        _ geometry: SpaceOverviewGeometry
    ) -> SpaceOverviewRoom? {
        guard art.mode == .panels || space.windows[place].isPlate,
            let own = space.windows[place].frame
        else { return nil }
        func rect(_ frame: CGRect) -> CGRect {
            geometry.local(frame, pan: space.pan.target)
        }
        let front = space.windows.dropFirst(place + 1)
            .filter { $0.id != model.lift?.window }
            .compactMap(\.frame).map(rect)
        let whole = rect(own)
        let area = geometry.rect(index)
        let left = bounds.minX - area.minX
        // One that comes to rest out of sight is still seen leaving.
        let stays =
            whole.maxX > left && whole.minX < left + bounds.width
        return SpaceOverviewRoom(
            whole: whole,
            within: CGRect(
                x: stays ? left : whole.minX,
                y: 0,
                width: stays ? bounds.width : whole.width,
                height: area.height
            ),
            covers: front
                + countRests[space.id, default: []]
                .map { $0.insetBy(dx: -4, dy: -4) }
        )
    }

    private func layer(of id: WindowID) -> SpaceOverviewWindowLayer {
        if let layer = windowLayers[id] { return layer }
        let layer = SpaceOverviewWindowLayer()
        windowLayers[id] = layer
        return layer
    }

    private func draw(
        _ window: SpaceOverviewSpace.Window,
        _ layer: SpaceOverviewWindowLayer,
        _ rect: CGRect,
        _ radius: CGFloat,
        room: SpaceOverviewRoom?,
        geometry: SpaceOverviewGeometry,
        lifted: Bool = false
    ) {
        let panels = art.mode == .panels
        let solid = panels || window.isPlate
        layer.draw(
            rect,
            picture: art.pictures[window.id],
            standIn: .init(
                icon: art.icon(window.info.pid),
                title: solid ? DesktopsText.title(of: window.info) : nil,
                ink: solid ? surface.ink : paint.ink,
                room: room ?? SpaceOverviewRoom(size: rect.size),
                scale: self.window?.backingScaleFactor ?? 2
            ),
            look: .init(
                radius: radius,
                fades: model.fades(window.id),
                isLifted: lifted,
                isPlate: window.isPlate,
                fill: solid ? surface.fill : paint.ground,
                edge: solid ? surface.edge : paint.edge,
                edgeWidth: solid ? 1 : 0.5,
                buttons: solid
                    ? CellPlateButtonsPicture(
                        scale: geometry.scale,
                        lightInk: surface.wantsLightInk,
                        isSelected: model.selection?.window == window.id
                    ) : nil,
                grow: geometry.drawnScale / geometry.scale,
                isRaised: panels && window.isFloating,
                showsPlaceholder: art.showsPlaceholders
            ),
            paint: paint
        )
    }

    /// The window in the hand, on every screen it reaches.
    func drawLift(_ geometry: SpaceOverviewGeometry) {
        guard let lift = model.lift, let place = model.place(of: lift.window)
        else { return }
        let space = place.column.spaces[place.index]
        guard
            let index = space.windows.firstIndex(where: {
                $0.id == lift.window
            })
        else { return }
        let rect = lift.rect.offsetBy(
            dx: -column.frame.minX,
            dy: -column.frame.minY
        )
        let layer = layer(of: lift.window)
        layer.box.opacity = 1
        draw(
            space.windows[index],
            layer,
            rect,
            radius(geometry),
            // Nothing covers it, whatever did where it came from.
            room: space.windows[index].frame.map {
                let own = place.column.geometry.rect(
                    $0,
                    in: place.index,
                    pan: 0
                )
                return SpaceOverviewRoom(size: own.size)
            },
            geometry: place.column.geometry,
            lifted: true
        )
        if layer.box.superlayer !== front.layer {
            front.layer?.addSublayer(layer.box)
        }
    }
}
