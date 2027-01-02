import AppKit
import KiwiDeskCore

/// One screen of the Space overview (#4528). Draws the shared model's
/// column for its screen; keeps no state of the desk.
@MainActor
final class SpaceOverviewView: NSView {
    let model: SpaceOverviewModel
    let column: SpaceOverviewColumn
    let art: SpaceOverviewArt
    var look: SpaceBarLook { didSet { repaint() } }
    var ringHex: String { didSet { repaint() } }
    /// Whether the line at the bottom stands on this screen.
    let showsLine: Bool

    private(set) var paint: SpaceOverviewPaint
    private(set) var surface: SpaceOverviewSurface
    private let ground = CALayer()
    private let blur = CALayer()
    private let scrim = CALayer()
    private let plates = CALayer()
    let windows = CALayer()
    let marks = CALayer()
    private let base = SpaceOverviewLayerView()
    let shelves = SpaceOverviewLayerView()
    /// Windows in flight, over every Space and its bars.
    let air = SpaceOverviewLayerView()
    let chips = SpaceOverviewLayerView()
    let front = SpaceOverviewLayerView()
    let ring = CALayer()
    let ringGap = CALayer()
    let hover = CALayer()
    /// The held windows' places, and what the hand shows.
    var slots: [WindowID: SpaceOverviewSlotLayer] = [:]
    var handIcons: [CALayer] = []
    let badge = SpaceOverviewBadge()
    let edgeFrame = CALayer()
    let edgeGap = CALayer()
    let edge = CALayer()
    private let drops = CALayer()
    private var plateLayers: [SpaceID: CALayer] = [:]
    var windowLayers: [WindowID: SpaceOverviewWindowLayer] = [:]
    var shelfBoxes: [SpaceID: SpaceOverviewShelfBox] = [:]
    var names: [SpaceID: ShelfChipView] = [:]
    var areaNames: [SpaceID: ShelfChipView] = [:]
    var counts: [String: ShelfChipView] = [:]
    /// Where each Space's counts stand once nothing slides, from its
    /// top left, whether they are in sight yet or not.
    var countRests: [SpaceID: [CGRect]] = [:]
    let line = ShelfChipView()
    /// "Show live previews…", beside the line.
    let entry = ShelfChipView()
    var isOnEntry = false
    private var gateToken: NSObjectProtocol?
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
        surface = SpaceOverviewSurface(look, paint: paint)
        super.init(frame: CGRect(origin: .zero, size: column.frame.size))
        wantsLayer = true
        for view in [base, shelves, air, chips, front] {
            view.frame = bounds
            view.autoresizingMask = [.width, .height]
            addSubview(view)
        }
        for chip in [line, entry] { chips.addSubview(chip) }
        for layer in [ground, blur, scrim, plates, windows, marks, drops] {
            layer.frame = bounds
            base.layer?.addSublayer(layer)
        }
        for layer in [ringGap, ring, hover] { marks.addSublayer(layer) }
        ringGap.borderWidth = 2.5
        ring.borderWidth = 3
        hover.borderWidth = 1.5
        for layer in [edgeFrame, edgeGap, edge] { drops.addSublayer(layer) }
        for layer in [ground, blur] { layer.contentsGravity = .resize }
        track()
        repaint()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Repaints when Reduce transparency or Increase Contrast flips.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        dropGate()
        guard window != nil else { return }
        gateToken = LiquidGlassGate.observe { [weak self] in
            self?.repaint()
            self?.model.oweShelves()
        }
    }

    private func dropGate() {
        guard let gateToken else { return }
        NSWorkspace.shared.notificationCenter.removeObserver(gateToken)
        self.gateToken = nil
    }

    isolated deinit { dropGate() }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        repaint()
        model.oweShelves()
    }

    func repaint() {
        paint = SpaceOverviewPaint(effectiveAppearance, ring: ringHex)
        surface = SpaceOverviewSurface(look, paint: paint)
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
        // First, since a panel's title keeps clear of the counts.
        drawChips(geometry)
        drawWindows(geometry)
        drawShelves(geometry)
        drawEdge(geometry)
        drawLift(geometry)
        drawRing(geometry)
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
                takesDrop(space.id)
                ? paint.ring.copy(alpha: 0.2) : paint.ground
            wash?.opacity =
                takesDrop(space.id)
                    || model.lift?.answer.refusal != nil
                        && model.lift?.target == space.id
                ? 1 : isLeftOut(space) ? 0.65 : 0
            layer.isHidden = !layer.frame.intersects(bounds)
        }
    }

    /// Whether a drop goes into the Space beside no window of it.
    func takesDrop(_ space: SpaceID) -> Bool {
        model.lift?.landing == .space(space)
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
