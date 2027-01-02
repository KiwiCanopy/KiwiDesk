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
        var empty = Set<WindowID>()
        let lift = model.lift
        for (index, space) in column.spaces.enumerated() {
            for (place, window) in space.windows.enumerated() {
                guard let frame = space.drawn[window.id] else { continue }
                let rect = geometry.rect(frame, in: index, pan: space.pan.x)
                // Behind what stands in front of the window, as it was.
                let isPlaced = model.isPlaced(window.id, in: space)
                if model.isAway(window.id, from: space) {
                    empty.insert(window.id)
                    order.append(drawSlot(window.id, rect, geometry, index))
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
                    geometry: geometry,
                    isPanel: isPanel(window, in: space)
                )
                layer.show(
                    dropMark(window.id, isPlaced: isPlaced),
                    radius: radius(geometry)
                )
                drawPick(place, in: space, layer, index, geometry)
                layer.box.opacity = Float(space.grow.x)
                guard !space.flying.contains(window.id) else {
                    flying.append(layer.box)
                    continue
                }
                layer.clip(to: geometry.rect(index))
                order.append(layer.box)
            }
        }
        alive.formUnion(lift?.inHand.map(\.id) ?? [])
        slots = slots.filter { empty.contains($0.key) }
        for (id, layer) in windowLayers where !alive.contains(id) {
            layer.box.removeFromSuperlayer()
            windowLayers[id] = nil
        }
        order = placeRings(in: order + flying, geometry)
        let first = flying.first.flatMap { box in
            order.firstIndex { $0 === box }
        }
        stack(order[..<(first ?? order.count)], in: windows)
        stack(order[(first ?? order.count)...], in: air.layer)
    }

    private func stack(_ order: ArraySlice<CALayer>, in host: CALayer?) {
        guard let host else { return }
        let same = (host.sublayers ?? []).elementsEqual(order) { $0 === $1 }
        guard !same else { return }
        for layer in order where layer.superlayer !== host {
            layer.removeFromSuperlayer()
        }
        host.sublayers = Array(order)
    }

    /// Where a panel's icon and title may stand: what its Space, the
    /// screen's sides, the windows in front and the counts leave of it,
    /// all at rest and from the Space's top left, so nothing jumps
    /// while a window, a row or the stack slides on its own, or the
    /// Spaces grow. Under the fingers a row's rest goes with them.
    func room(
        of place: Int,
        in space: SpaceOverviewSpace,
        _ index: Int,
        _ geometry: SpaceOverviewGeometry
    ) -> SpaceOverviewRoom? {
        guard isPanel(space.windows[place], in: space),
            let own = space.windows[place].frame
        else { return nil }
        func rect(_ frame: CGRect) -> CGRect {
            geometry.local(frame, pan: space.pan.target)
        }
        let front = space.windows.dropFirst(place + 1)
            .filter {
                space.makesRoom || !model.isAway($0.id, from: space)
            }
            .compactMap(\.frame).map(rect)
        let whole = rect(own)
        let area = geometry.restSize(index)
        let left = (area.width - bounds.width) / 2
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
            covers: front + bars(space) { geometry.local($0, pan: 0) }
                + countRests[space.id, default: []]
                .map { $0.insetBy(dx: -4, dy: -4) }
        )
    }

    /// Whether `window` shows its icon and title: for want of a picture,
    /// or since its shape in the room made for a drop would leave too
    /// little of its own. By the shape it will have, so it is settled
    /// before the window gets there.
    private func isPanel(
        _ window: SpaceOverviewSpace.Window,
        in space: SpaceOverviewSpace
    ) -> Bool {
        if art.mode == .panels || window.isPlate { return true }
        guard space.makesRoom, let place = window.frame?.size else {
            return false
        }
        return !SpaceOverviewWindowLayer.keepsPicture(
            of: window.size,
            in: place
        )
    }

    /// The mark of a held window in its gap, and of a swap's other one.
    private func dropMark(
        _ id: WindowID,
        isPlaced: Bool
    ) -> (mark: SpaceOverviewDropMark, opacity: Double)? {
        if isPlaced { return (SpaceOverviewDropMark(paint), 1) }
        guard model.lift?.swap?.target == id, swapShare > 0 else {
            return nil
        }
        return (SpaceOverviewDropMark(paint), swapShare)
    }

    /// How far a swap's marks have faded in; at once without motion.
    private var swapShare: Double {
        guard let lift = model.lift else { return 0 }
        return model.still ? (lift.room == nil ? 0 : 1) : lift.settled.x
    }

    /// The dashes of a window picked up by key, where it still is.
    private func drawPick(
        _ place: Int,
        in space: SpaceOverviewSpace,
        _ layer: SpaceOverviewWindowLayer,
        _ index: Int,
        _ geometry: SpaceOverviewGeometry
    ) {
        let window = space.windows[place]
        guard model.carry.contains(window.id),
            !model.isPlaced(window.id, in: space),
            model.lift?.ids.contains(window.id) != true,
            let whole = space.drawn[window.id].map({
                geometry.rect($0, in: index, pan: space.pan.x)
            })
        else { return layer.pick.hide() }
        let front = space.windows.dropFirst(place + 1)
            .compactMap { space.drawn[$0.id] }
            .map { geometry.cut($0, in: index, pan: space.pan.x) }
        let sight = SpaceOverviewRoom(
            whole: whole,
            within: geometry.rect(index).intersection(bounds),
            covers: front
                + bars(space) { geometry.rect($0, in: index, pan: 0) }
        )
        layer.pick.draw(
            on: CGRect(origin: .zero, size: whole.size),
            radius: radius(geometry),
            free: sight.free,
            number: model.pickNumber(of: window.id),
            fades: model.fades(window.id),
            paint: paint,
            scale: self.window?.backingScaleFactor ?? 2
        )
    }

    private func drawSlot(
        _ id: WindowID,
        _ rect: CGRect,
        _ geometry: SpaceOverviewGeometry,
        _ index: Int
    ) -> CALayer {
        let slot = slots[id] ?? SpaceOverviewSlotLayer()
        slots[id] = slot
        let guest = model.lift?.swap?.target.flatMap { other in
            model.place(of: other).flatMap {
                $0.column.spaces[$0.index].window(other)?.info
            }
        }
        let whole = GeometryUtils.systemWindowCornerRadius
        slot.draw(
            SpaceOverviewGeometry.cut(rect, to: geometry.rect(index)),
            seen: rect.intersection(geometry.rect(index))
                .intersection(bounds),
            radius: whole * geometry.drawnScale,
            paint: paint,
            guest: guest.flatMap { info in
                swapShare == 0
                    ? nil
                    : .init(
                        icon: art.icon(info.pid),
                        title: DesktopsText.title(of: info),
                        ink: paint.ink,
                        scale: self.window?.backingScaleFactor ?? 2,
                        mark: SpaceOverviewDropMark(paint),
                        opacity: swapShare
                    )
            }
        )
        return slot.box
    }

    /// What each side with a bar takes off the Space: the bar stands
    /// over the windows there and never slides with them. `placed`
    /// puts a frame of the Space where the caller measures.
    private func bars(
        _ space: SpaceOverviewSpace,
        placed: (CGRect) -> CGRect
    ) -> [CGRect] {
        let area = placed(space.area)
        let open = placed(space.region)
        return [
            area.divided(
                atDistance: open.minX - area.minX,
                from: .minXEdge
            ).slice,
            area.divided(
                atDistance: area.maxX - open.maxX,
                from: .maxXEdge
            ).slice,
            area.divided(
                atDistance: open.minY - area.minY,
                from: .minYEdge
            ).slice,
            area.divided(
                atDistance: area.maxY - open.maxY,
                from: .maxYEdge
            ).slice,
        ]
    }

    func layer(of id: WindowID) -> SpaceOverviewWindowLayer {
        if let layer = windowLayers[id] { return layer }
        let layer = SpaceOverviewWindowLayer()
        windowLayers[id] = layer
        return layer
    }

    func draw(
        _ window: SpaceOverviewSpace.Window,
        _ layer: SpaceOverviewWindowLayer,
        _ rect: CGRect,
        _ radius: CGFloat,
        room: SpaceOverviewRoom?,
        geometry: SpaceOverviewGeometry,
        isPanel: Bool? = nil,
        lifted: Bool = false
    ) {
        let panels = art.mode == .panels
        let solid = isPanel ?? (panels || window.isPlate)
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
                isPlate: window.isPlate || solid && !panels,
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
}
