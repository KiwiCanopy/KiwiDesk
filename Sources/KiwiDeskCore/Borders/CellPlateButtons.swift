import AppKit

/// A plate's close and minimize buttons (#3854), drawn at the size
/// and place macOS gives a window's. Grey at rest, as on a window
/// in the background; both take their colours and symbols while
/// the pointer is over them. No zoom button (ruling, 2026-12-11).
@MainActor
final class CellPlateButtons: NSView {
    enum Button: CaseIterable {
        case close, minimize
    }

    /// macOS's own: a 14 pt button, 9 pt in from the corner, one
    /// every 23 pt.
    static let diameter: CGFloat = 14
    static let inset: CGFloat = 9
    static let pitch: CGFloat = 23
    /// The room kept between the buttons and the app's icon.
    static let iconGap: CGFloat = 4

    /// The pair's frame on a plate of `size` whose icon sits at
    /// `icon`, nil where the pair would not fit or would touch the
    /// icon: about 60 pt of width (ruling, 2026-12-11).
    static func frame(on size: CGSize, icon: CGRect) -> CGRect? {
        let count = CGFloat(Button.allCases.count)
        let pair = CGRect(
            x: inset,
            y: inset,
            width: diameter + (count - 1) * pitch,
            height: diameter
        )
        guard pair.maxX + inset <= size.width,
            pair.maxY + inset <= size.height,
            !pair.insetBy(dx: -iconGap, dy: -iconGap).intersects(icon)
        else { return nil }
        return pair
    }

    var onPress: (Button) -> Void = { _ in }
    /// Whether the pointer is over the pair: the buttons wear
    /// their colours.
    private(set) var lit = false {
        didSet { if lit != oldValue { needsDisplay = true } }
    }
    /// Whether the fill under the pair wants light ink: the grey
    /// is drawn from it.
    var lightInk = true {
        didSet { if lightInk != oldValue { needsDisplay = true } }
    }
    private var pressed: Button?
    private var tracking: NSTrackingArea?

    override var isFlipped: Bool { true }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// The button under `point`, in the view's own coordinates.
    func button(at point: CGPoint) -> Button? {
        Button.allCases.first { circle($0).contains(point) }
    }

    /// Only a button takes a click: the gap between them is the
    /// plate's, which opens the window.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let superview else { return nil }
        let local = convert(point, from: superview)
        return button(at: local) == nil ? nil : self
    }

    /// Sets the lit state as the pointer would; the render tests'
    /// door, since no pointer moves there.
    func light(_ on: Bool) { lit = on }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        // `.activeAlways`: the plate's app is never the active one.
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self
        )
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { lit = true }
    override func mouseExited(with event: NSEvent) { lit = false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        pressed = button(at: convert(event.locationInWindow, from: nil))
    }

    /// A press acts on release over the button it began on, as a
    /// window's own button does.
    override func mouseUp(with event: NSEvent) {
        defer { pressed = nil }
        let point = convert(event.locationInWindow, from: nil)
        guard let pressed, button(at: point) == pressed else { return }
        onPress(pressed)
    }

    override func draw(_ dirtyRect: NSRect) {
        for button in Button.allCases {
            let rect = circle(button)
            (lit ? Self.colour(button) : grey).setFill()
            NSBezierPath(ovalIn: rect).fill()
            if lit { drawSymbol(button, in: rect) }
        }
    }

    private var grey: NSColor {
        lightInk
            ? NSColor.white.withAlphaComponent(0.28)
            : NSColor.black.withAlphaComponent(0.18)
    }

    private func circle(_ button: Button) -> CGRect {
        let index = CGFloat(
            Button.allCases.firstIndex(of: button) ?? 0
        )
        return CGRect(
            x: index * Self.pitch,
            y: 0,
            width: Self.diameter,
            height: Self.diameter
        )
    }

    /// The traffic-light colours macOS draws.
    private static func colour(_ button: Button) -> NSColor {
        switch button {
        case .close:
            NSColor(srgbRed: 1, green: 0.373, blue: 0.341, alpha: 1)
        case .minimize:
            NSColor(srgbRed: 0.996, green: 0.737, blue: 0.180, alpha: 1)
        }
    }

    private func drawSymbol(_ button: Button, in rect: CGRect) {
        let path = NSBezierPath()
        path.lineWidth = 1.3
        path.lineCapStyle = .round
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r: CGFloat = 3.3
        switch button {
        case .close:
            path.move(to: CGPoint(x: c.x - r, y: c.y - r))
            path.line(to: CGPoint(x: c.x + r, y: c.y + r))
            path.move(to: CGPoint(x: c.x - r, y: c.y + r))
            path.line(to: CGPoint(x: c.x + r, y: c.y - r))
        case .minimize:
            path.move(to: CGPoint(x: c.x - r - 0.7, y: c.y))
            path.line(to: CGPoint(x: c.x + r + 0.7, y: c.y))
        }
        NSColor.black.withAlphaComponent(0.5).setStroke()
        path.stroke()
    }
}
