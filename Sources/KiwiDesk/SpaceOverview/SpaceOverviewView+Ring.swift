import AppKit
import KiwiDeskCore

/// The ring round the selected window, and the lighter one under the
/// pointer.
extension SpaceOverviewView {
    func drawRing(_ geometry: SpaceOverviewGeometry) {
        let round = ringed(geometry)
        for (layer, out) in [(ringGap, 2.5), (ring, 5.0)] {
            layer.isHidden = round == nil
            layer.opacity = Float(model.chrome.x)
            guard let round else { continue }
            layer.frame = round.rect.insetBy(dx: -out, dy: -out)
            layer.cornerRadius = round.radius + out
        }
        ring.borderColor = paint.ring
        ringGap.borderColor = paint.ringGap
        hover.borderColor = paint.hover
        hover.isHidden = true
        guard let id = hovered, let place = model.place(of: id),
            let frame = column.spaces[place.index].drawn[id]
        else { return }
        hover.isHidden = false
        hover.opacity = Float(model.chrome.x)
        hover.frame = geometry.cut(
            frame,
            in: place.index,
            pan: column.spaces[place.index].pan.x
        ).insetBy(dx: -1.5, dy: -1.5)
        hover.cornerRadius = radius(geometry) + 1.5
    }

    /// `order` with each ring behind the windows that stand in front
    /// of its own. Any other ring stays over all that are in their
    /// Spaces, and the one of a window in flight goes along with it.
    func placeRings(
        in order: [CALayer],
        _ geometry: SpaceOverviewGeometry
    ) -> [CALayer] {
        var order = order
        let selected = model.lift == nil ? model.selection?.window : nil
        for (id, rings) in [(selected, [ringGap, ring]), (hovered, [hover])] {
            let front = id.map { covers(of: $0, geometry) } ?? []
            let place = order.firstIndex { layer in
                front.contains { $0 === layer }
            }
            if let place {
                order.insert(contentsOf: rings, at: place)
            } else if let id, flies(id) {
                order += rings
            }
        }
        // Always in one order, whichever comes back.
        let all: [CALayer] = [ringGap, ring, hover]
        let above = all.filter { ring in
            !order.contains { $0 === ring }
        }
        let same = marks.sublayers?.elementsEqual(above) { $0 === $1 } ?? false
        if !same { marks.sublayers = above }
        return order
    }

    private func flies(_ id: WindowID) -> Bool {
        column.spaces.contains { $0.flying.contains(id) }
    }

    /// The windows over `id`; empty where nothing covers it, or where
    /// they would leave too little of its ring.
    private func covers(
        of id: WindowID,
        _ geometry: SpaceOverviewGeometry
    ) -> [CALayer] {
        guard let (column, index) = model.place(of: id),
            column === self.column
        else { return [] }
        let space = column.spaces[index]
        guard !space.flying.contains(id), let frame = space.drawn[id],
            let own = space.windows.firstIndex(where: { $0.id == id })
        else { return [] }
        let whole = geometry.cut(frame, in: index, pan: space.pan.x)
        var boxes: [CALayer] = []
        var rects: [CGRect] = []
        func cover(_ id: WindowID, _ rect: CGRect) {
            guard let box = windowLayers[id]?.box,
                SpaceOverviewRing.covers(rect, whole)
            else { return }
            boxes.append(box)
            rects.append(rect)
        }
        for window in space.windows[(own + 1)...]
        where !space.flying.contains(window.id) {
            guard let over = space.drawn[window.id] else { continue }
            cover(
                window.id,
                geometry.cut(over, in: index, pan: space.pan.x)
            )
        }
        // One in flight is over every Space, and uncut.
        for (index, space) in column.spaces.enumerated() {
            for id in space.flying {
                guard let over = space.drawn[id] else { continue }
                cover(id, geometry.rect(over, in: index, pan: space.pan.x))
            }
        }
        let share = SpaceOverviewRing.share(
            of: whole,
            leftBy: rects,
            in: bounds
        )
        return share < SpaceOverviewRing.leastShare ? [] : boxes
    }

    /// The window under the pointer, unless the ring is on it.
    private var hovered: WindowID? {
        guard model.lift == nil, let id = model.hover,
            id != model.selection?.window,
            model.standing?.placed.contains(id) != true,
            model.place(of: id)?.column === column
        else { return nil }
        return id
    }

    /// The one ring: round the Space a drop goes into, else the
    /// selected window, else its empty Space.
    private func ringed(
        _ geometry: SpaceOverviewGeometry
    ) -> (rect: CGRect, radius: CGFloat)? {
        if let lift = model.lift {
            guard let target = lift.target, takesDrop(target),
                let index = column.index(of: target)
            else { return nil }
            return (
                geometry.rect(index),
                plateRadius(column.spaces[index], geometry)
            )
        }
        guard let selection = model.selection,
            selection.display == column.display,
            let index = column.index(of: selection.space)
        else { return nil }
        let space = column.spaces[index]
        guard let id = selection.window else {
            return model.query.isEmpty
                ? (geometry.rect(index), plateRadius(space, geometry)) : nil
        }
        return space.drawn[id].map {
            (
                space.flying.contains(id)
                    ? geometry.rect($0, in: index, pan: space.pan.x)
                    : geometry.cut($0, in: index, pan: space.pan.x),
                radius(geometry)
            )
        }
    }
}
