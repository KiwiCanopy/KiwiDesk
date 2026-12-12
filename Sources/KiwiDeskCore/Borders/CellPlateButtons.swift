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
    /// The button held under the pointer, drawn darker, as a
    /// window's own button is while pressed.
    private(set) var held: Button? {
        didSet { if held != oldValue { needsDisplay = true } }
    }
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

    /// Only a shown button takes a click: the gap between them is
    /// the plate's, which opens the window. The override replaces
    /// AppKit's own skip of a hidden view.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard !isHiddenOrHasHiddenAncestor, let superview
        else { return nil }
        let local = convert(point, from: superview)
        return button(at: local) == nil ? nil : self
    }

    /// Sets the lit state as the pointer would; the render tests'
    /// door, since no pointer moves there.
    func light(_ on: Bool) { lit = on }

    /// Holds `button` as a press would; the render tests' door.
    func hold(_ button: Button?) { held = button }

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

    // No exit arrives when the pair hides or its panel moves under
    // a still pointer.
    override func viewDidHide() {
        super.viewDidHide()
        rest()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        rest()
    }

    private func rest() {
        lit = false
        pressed = nil
        held = nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        pressed = button(at: convert(event.locationInWindow, from: nil))
        held = pressed
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        held = button(at: point) == pressed ? pressed : nil
    }

    /// A press acts on release over the button it began on, as a
    /// window's own button does.
    override func mouseUp(with event: NSEvent) {
        defer {
            pressed = nil
            held = nil
        }
        let point = convert(event.locationInWindow, from: nil)
        guard let pressed, button(at: point) == pressed else { return }
        onPress(pressed)
    }

    override func draw(_ dirtyRect: NSRect) {
        for button in Button.allCases {
            let rect = circle(button)
            fill(button).setFill()
            NSBezierPath(ovalIn: rect).fill()
            if lit { drawSymbol(button, in: rect) }
        }
    }

    private func fill(_ button: Button) -> NSColor {
        guard lit else { return grey }
        let colour = Self.colour(button)
        guard held == button else { return colour }
        return colour.blended(withFraction: 0.2, of: .black) ?? colour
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

    /// Each symbol in a deep shade of its own button's hue, as
    /// macOS draws it.
    private static func ink(_ button: Button) -> NSColor {
        switch button {
        case .close:
            NSColor(srgbRed: 0.627, green: 0.078, blue: 0, alpha: 1)
        case .minimize:
            NSColor(srgbRed: 0.753, green: 0.333, blue: 0, alpha: 1)
        }
    }

    private func drawSymbol(_ button: Button, in rect: CGRect) {
        let path = NSBezierPath()
        path.lineCapStyle = .round
        let c = CGPoint(x: rect.midX, y: rect.midY)
        switch button {
        case .close:
            let r: CGFloat = 2.65
            path.lineWidth = 1.7
            path.move(to: CGPoint(x: c.x - r, y: c.y - r))
            path.line(to: CGPoint(x: c.x + r, y: c.y + r))
            path.move(to: CGPoint(x: c.x - r, y: c.y + r))
            path.line(to: CGPoint(x: c.x + r, y: c.y - r))
        case .minimize:
            path.lineWidth = 2
            path.move(to: CGPoint(x: c.x - 3, y: c.y))
            path.line(to: CGPoint(x: c.x + 3, y: c.y))
        }
        var ink = Self.ink(button)
        if held == button {
            ink = ink.blended(withFraction: 0.2, of: .black) ?? ink
        }
        ink.setStroke()
        path.stroke()
    }
}
