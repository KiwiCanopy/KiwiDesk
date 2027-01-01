import AppKit
import KiwiDeskCore

/// What the pointer carries in the Space overview (#4528): the windows
/// as a stack, or their apps' icons while they stand in their gaps;
/// and before that the bar at the edge they would go to.
extension SpaceOverviewView {
    /// Right of and below the pointer.
    private static let iconGap: CGFloat = 12
    private static let iconSide: CGFloat = 32
    private static let iconStep: CGFloat = 12
    private static let barWidth: CGFloat = 5

    func drawLift(_ geometry: SpaceOverviewGeometry) {
        for icon in handIcons { icon.isHidden = true }
        guard let lift = model.lift else {
            badge.draw(nil, at: .zero, fill: paint.ring, scale: pixels)
            return
        }
        let icons = lift.settled.x
        let stack = lift.inHand
        // A swap's window gives way to its icon; else the gaps have it.
        let share = lift.swap == nil ? 1 : 1 - icons
        var order: [CALayer] = []
        for (index, item) in stack.enumerated() {
            let layer = layer(of: item.id)
            drawHeld(item, lift.rect(index, of: item), layer, geometry)
            layer.box.opacity =
                index > SpaceOverviewLift.behind ? 0 : Float(share)
            order.insert(layer.box, at: 0)
        }
        drawIcons(lift, icons)
        drawBadge(lift, icons)
        order += handIcons.reversed() + [badge.layer]
        let same =
            front.layer?.sublayers?.elementsEqual(order) { $0 === $1 } ?? false
        if !same { front.layer?.sublayers = order }
    }

    private func drawHeld(
        _ item: SpaceOverviewLift.Item,
        _ rect: CGRect,
        _ layer: SpaceOverviewWindowLayer,
        _ geometry: SpaceOverviewGeometry
    ) {
        let home = model.place(ofSpace: item.from)?.column.geometry ?? geometry
        // Its size there, whatever it was drawn at as it went on.
        let size = item.window.frame.map { home.local($0, pan: 0).size }
        draw(
            item.window,
            layer,
            own(rect),
            radius(geometry) * rect.width
                / max(size?.width ?? item.start.width, 1),
            // Nothing covers it, whatever did where it came from.
            room: size.map { SpaceOverviewRoom(size: $0) },
            geometry: home,
            lifted: true
        )
        layer.show(nil, radius: 0)
        layer.pick.hide()
    }

    /// One per app, the grabbed window's in front, nearest the pointer;
    /// the others step right behind it in pick order.
    private func drawIcons(_ lift: SpaceOverviewLift, _ share: Double) {
        let pids = handApps(lift)
        while handIcons.count < pids.count {
            let icon = CALayer()
            icon.contentsGravity = .resizeAspect
            handIcons.append(icon)
        }
        let at = own(CGRect(origin: lift.at, size: .zero)).origin
        for (index, pid) in pids.enumerated() {
            let icon = handIcons[index]
            icon.isHidden = share == 0
            icon.opacity = Float(share)
            icon.contents = art.icon(pid)
            icon.frame = CGRect(
                x: at.x + Self.iconGap + CGFloat(index) * Self.iconStep,
                y: at.y + Self.iconGap,
                width: Self.iconSide,
                height: Self.iconSide
            )
        }
    }

    private func handApps(_ lift: SpaceOverviewLift) -> [pid_t] {
        let front = lift.items.filter { $0.id == lift.grabbed }
        var pids: [pid_t] = []
        for item in front + lift.items
        where !pids.contains(item.window.info.pid) {
            pids.append(item.window.info.pid)
        }
        return Array(pids.prefix(3))
    }

    /// At the top right corner of what the hand shows.
    private func drawBadge(_ lift: SpaceOverviewLift, _ icons: Double) {
        let isSwap: Bool
        if case .swap = lift.landing { isSwap = true } else { isSwap = false }
        let face: SpaceOverviewBadge.Face? =
            isSwap
            ? .swap : lift.items.count > 1 ? .count(lift.items.count) : nil
        let corner: CGPoint
        if icons > 0.5 || lift.inHand.isEmpty {
            let at = own(CGRect(origin: lift.at, size: .zero)).origin
            let last = CGFloat(handApps(lift).count - 1) * Self.iconStep
            corner = CGPoint(
                x: at.x + Self.iconGap + last + Self.iconSide + 4,
                y: at.y + Self.iconGap - 4
            )
        } else {
            let shown = lift.inHand.enumerated()
                .prefix(SpaceOverviewLift.behind + 1)
                .map { own(lift.rect($0, of: $1)) }
            corner = CGPoint(
                x: shown.map(\.maxX).max() ?? 0,
                y: shown.map(\.minY).min() ?? 0
            )
        }
        badge.draw(face, at: corner, fill: paint.ring, scale: pixels)
    }

    private var pixels: CGFloat { window?.backingScaleFactor ?? 2 }

    /// A global rect in this screen's own points.
    private func own(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -column.frame.minX, dy: -column.frame.minY)
    }

    // MARK: the edge

    /// A bar where the windows would go in, until they stand there.
    func drawEdge(_ geometry: SpaceOverviewGeometry) {
        for layer in [edgeGap, edge, edgeFrame] { layer.isHidden = true }
        guard let lift = model.lift, lift.room?.emptiesHand != true,
            case .beside(let id, let side, let spaceID) = lift.landing,
            let index = column.index(of: spaceID)
        else { return }
        let space = column.spaces[index]
        guard let window = space.atRest.first(where: { $0.id == id }),
            let frame = window.frame, let flow = window.flow
        else { return }
        let whole = geometry.cut(frame, in: index, pan: space.pan.x)
        let seen = whole.intersection(geometry.rect(index))
            .intersection(bounds)
        guard !seen.isNull else { return }
        let wide = Self.barWidth + (paint.isStrong ? 2 : 0)
        let bar = SpaceOverviewEdge.bar(
            beside: seen,
            flow: flow,
            side: side,
            width: wide,
            within: geometry.rect(index).intersection(bounds)
        )
        for (layer, out, colour) in [
            (edgeGap, 1.5, paint.ringGap), (edge, 0.0, paint.ring),
        ] {
            layer.isHidden = false
            layer.frame = bar.insetBy(dx: -out, dy: -out)
            layer.cornerRadius = wide / 2 + out
            layer.backgroundColor = colour
        }
        edgeFrame.isHidden = false
        edgeFrame.frame = whole
        edgeFrame.cornerRadius = radius(geometry)
        edgeFrame.borderColor = paint.ring.copy(
            alpha: paint.isStrong ? 1 : 0.8
        )
        edgeFrame.borderWidth = paint.isStrong ? 2 : 1
    }
}

/// Where the bar of a drop next to a window stands.
enum SpaceOverviewEdge {
    /// In the gap beside `window`, and inside `space` where there is
    /// none.
    static func bar(
        beside window: CGRect,
        flow: DropFlow,
        side: NeighborSide,
        width: CGFloat,
        within space: CGRect
    ) -> CGRect {
        let isFirst = (side == .before) != flow.reversed
        let length = flow.horizontal ? window.height : window.width
        let long = max(length - 12, min(length, width))
        let most = space.insetBy(dx: 2 + width / 2, dy: 2 + width / 2)
        func middle(
            _ low: CGFloat,
            _ high: CGFloat,
            _ range: (CGFloat, CGFloat)
        )
            -> CGFloat
        {
            let wanted = isFirst ? low - 2 : high + 2
            return min(max(wanted, range.0), max(range.0, range.1))
        }
        if flow.horizontal {
            let x = middle(window.minX, window.maxX, (most.minX, most.maxX))
            return CGRect(
                x: x - width / 2,
                y: window.midY - long / 2,
                width: width,
                height: long
            )
        }
        let y = middle(window.minY, window.maxY, (most.minY, most.maxY))
        return CGRect(
            x: window.midX - long / 2,
            y: y - width / 2,
            width: long,
            height: width
        )
    }
}
