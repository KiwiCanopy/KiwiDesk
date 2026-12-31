import AppKit
import KiwiDeskCore

/// One screen of the Space overview (#4528). Draws the shared model's
/// column for its screen; keeps no state of the desk.
@MainActor
final class SpaceOverviewView: NSView {
    let model: SpaceOverviewModel
    let column: SpaceOverviewColumn
    let art: SpaceOverviewArt
    var look: SpaceBarLook { didSet { draw() } }
    var ringHex: String { didSet { repaint() } }
    /// Whether the line at the bottom stands on this screen.
    let showsLine: Bool

    private(set) var paint: SpaceOverviewPaint
    private let ground = CALayer()
    private let blur = CALayer()
    private let scrim = CALayer()
    private let plates = CALayer()
    private let windows = CALayer()
    let marks = CALayer()
    private let base = SpaceOverviewLayerView()
    let chips = SpaceOverviewLayerView()
    private let front = SpaceOverviewLayerView()
    let ring = CALayer()
    let ringGap = CALayer()
    let hover = CALayer()
    private let slot = CALayer()
    private var plateLayers: [SpaceID: CALayer] = [:]
    private var windowLayers: [WindowID: SpaceOverviewWindowLayer] = [:]
    var names: [SpaceID: ShelfChipView] = [:]
    var areaNames: [SpaceID: ShelfChipView] = [:]
    var counts: [String: ShelfChipView] = [:]
    let line = ShelfChipView()
    var press: SpaceOverviewPress?
    var elements: [SpaceOverviewElement] = []

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    init(
        model: SpaceOverviewModel,
        column: SpaceOverviewColumn,
        art: SpaceOverviewArt,
        look: SpaceBarLook,
        ringHex: String,
        showsLine: Bool
    ) {
        self.model = model
        self.column = column
        self.art = art
        self.look = look
        self.ringHex = ringHex
        self.showsLine = showsLine
        paint = SpaceOverviewPaint(NSApp.effectiveAppearance, ring: ringHex)
        super.init(frame: CGRect(origin: .zero, size: column.frame.size))
        wantsLayer = true
        for view in [base, chips, front] {
            view.frame = bounds
            view.autoresizingMask = [.width, .height]
            addSubview(view)
        }
        chips.addSubview(line)
        for layer in [ground, blur, scrim, plates, windows, marks] {
            layer.frame = bounds
            base.layer?.addSublayer(layer)
        }
        for layer in [ringGap, ring, hover] { marks.addSublayer(layer) }
        ringGap.borderWidth = 2.5
        ring.borderWidth = 3
        hover.borderWidth = 1.5
        slot.borderWidth = 1
        for layer in [ground, blur] { layer.contentsGravity = .resize }
        track()
        repaint()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        repaint()
    }

    func repaint() {
        paint = SpaceOverviewPaint(effectiveAppearance, ring: ringHex)
        draw()
    }

    /// Draws the model as it stands, with no animation of its own.
    func draw() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let geometry = column.geometry
        drawGround()
        drawSpaces(geometry)
        drawWindows(geometry)
        drawLift(geometry)
        drawRing(geometry)
        drawChips(geometry)
        drawLine()
    }

    /// A window's next picture, with nothing else drawn again.
    func show(_ picture: WindowPicture, of id: WindowID) {
        guard let layer = windowLayers[id] else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let isTaken = layer.takeNext(picture)
        CATransaction.commit()
        if !isTaken { draw() }
    }

    // MARK: the ground

    private func drawGround() {
        let wallpaper = art.wallpapers[column.display]
        let plain = wallpaper?.blurred == nil || paint.isPlain
        ground.contents = wallpaper?.sharp.contents
        ground.backgroundColor = wallpaper == nil ? paint.ground : nil
        blur.contents = wallpaper?.blurred
        blur.opacity = Float(model.ground.x)
        scrim.backgroundColor = paint.ground
        scrim.opacity = Float(model.ground.x) * (plain ? 1 : 0.45)
    }

    /// Search leaves out a Space without a match.
    func isLeftOut(_ space: SpaceOverviewSpace) -> Bool {
        !model.query.isEmpty
            && !space.windows.contains { model.matches.contains($0.id) }
    }

    private func drawSpaces(_ geometry: SpaceOverviewGeometry) {
        let wallpaper = art.wallpapers[column.display]?.sharp.contents
        let alive = Set(column.spaces.map(\.id))
        for (id, layer) in plateLayers where !alive.contains(id) {
            layer.removeFromSuperlayer()
            plateLayers[id] = nil
        }
        for (index, space) in column.spaces.enumerated() {
            let layer = plateLayers[space.id] ?? makePlate(space.id)
            layer.frame = geometry.rect(index)
            layer.contents = wallpaper
            layer.contentsRect = share(of: space)
            layer.backgroundColor = paint.ground
            layer.borderColor = paint.edge
            layer.borderWidth = 1 - geometry.zoom
            layer.cornerRadius =
                plateRadius(space, geometry) * (1 - geometry.zoom)
            layer.opacity = Float(space.grow.x)
            let wash = layer.sublayers?.first
            wash?.frame = layer.bounds
            wash?.backgroundColor =
                model.lift?.target == space.id
                    && model.lift?.refusal == nil
                ? paint.ring.copy(alpha: 0.2) : paint.ground
            wash?.opacity =
                model.lift?.target == space.id
                ? 1 : isLeftOut(space) ? 0.65 : 0
            layer.isHidden = !layer.frame.intersects(bounds)
        }
    }

    private func makePlate(_ id: SpaceID) -> CALayer {
        let layer = CALayer()
        layer.masksToBounds = true
        layer.contentsGravity = .resize
        layer.minificationFilter = .trilinear
        layer.addSublayer(CALayer())
        plates.addSublayer(layer)
        plateLayers[id] = layer
        return layer
    }

    /// The part of the screen's wallpaper behind `space`.
    private func share(of space: SpaceOverviewSpace) -> CGRect {
        let screen = column.frame
        return CGRect(
            x: (space.bounds.minX - screen.minX) / screen.width,
            y: (space.bounds.minY - screen.minY) / screen.height,
            width: space.bounds.width / screen.width,
            height: space.bounds.height / screen.height
        )
    }

    /// Concentric with the windows nearest the Space's edge, so none
    /// stands out past its corners.
    func plateRadius(
        _ space: SpaceOverviewSpace,
        _ geometry: SpaceOverviewGeometry
    ) -> CGFloat {
        let size = space.bounds.size
        let gap = space.inside.compactMap(\.frame)
            .flatMap {
                [
                    $0.minX, $0.minY,
                    size.width - $0.maxX, size.height - $0.maxY,
                ]
            }
            // A scrolled row runs past the edge.
            .filter { $0 > -0.5 }.min().map { max(0, $0) }
        guard let gap else { return Self.mostRadius }
        return min(
            Self.mostRadius,
            radius(geometry) + gap * geometry.drawnScale
        )
    }

    private static let mostRadius: CGFloat = 14

    // MARK: the windows

    func radius(_ geometry: SpaceOverviewGeometry) -> CGFloat {
        GeometryUtils.systemWindowCornerRadius * geometry.drawnScale
    }

    private func drawWindows(_ geometry: SpaceOverviewGeometry) {
        var order: [CALayer] = []
        var flying: [CALayer] = []
        var alive = Set<WindowID>()
        for (index, space) in column.spaces.enumerated() {
            for window in space.windows {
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
                draw(window, layer, rect, radius(geometry), lifted: false)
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
        order += flying
        let same =
            windows.sublayers?.elementsEqual(order) { $0 === $1 } ?? false
        if !same { windows.sublayers = order }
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
        lifted: Bool
    ) {
        layer.draw(
            rect,
            picture: art.pictures[window.id],
            icon: art.icon(window.info.pid),
            look: .init(
                radius: radius,
                fades: model.fades(window.id),
                isLifted: lifted,
                plate: window.isPlate ? plateFill : nil,
                showsPlaceholder: art.showsPlaceholders
            ),
            paint: paint
        )
    }

    /// The window in the hand, on every screen it reaches.
    private func drawLift(_ geometry: SpaceOverviewGeometry) {
        guard let lift = model.lift, let place = model.place(of: lift.window),
            let window = place.column.spaces[place.index].window(lift.window)
        else { return }
        let rect = lift.rect.offsetBy(
            dx: -column.frame.minX,
            dy: -column.frame.minY
        )
        let layer = layer(of: lift.window)
        layer.box.opacity = 1
        draw(window, layer, rect, radius(geometry), lifted: true)
        if layer.box.superlayer !== front.layer {
            front.layer?.addSublayer(layer.box)
        }
    }
}

/// A flipped, layered host that never takes the pointer.
final class SpaceOverviewLayerView: NSView {
    override var isFlipped: Bool { true }
    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
