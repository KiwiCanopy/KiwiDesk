import AppKit

/// Words and symbols on KiwiShelf's surface, in the Space Bar's look:
/// a name, a count or a line of hints in the Space overview (#4528).
/// It takes no press and says nothing to VoiceOver; its host does.
@MainActor
public final class ShelfChipView: NSView {
    public enum Part: Equatable, Sendable {
        case text(String)
        /// An SF Symbol's name.
        case symbol(String)
    }

    public struct Face: Equatable, Sendable {
        public var parts: [Part]
        /// Wears the current Space's ink and indicator.
        public var isCurrent: Bool
        public var isBold: Bool
        public var textSize: CGFloat
        public var height: CGFloat

        public init(
            _ parts: [Part],
            isCurrent: Bool = false,
            isBold: Bool = true,
            textSize: CGFloat = 11,
            height: CGFloat = 18
        ) {
            self.parts = parts
            self.isCurrent = isCurrent
            self.isBold = isBold
            self.textSize = textSize
            self.height = height
        }
    }

    /// The least of its Fill a name on a picture keeps (#4528).
    static let leastFill: CGFloat = 0.5
    private static let gap: CGFloat = 5

    private let plate = ShelfPlateView()
    private let words = ShelfChipWords()
    private let accentClip = NSView()
    private let accent = SheenRimView()
    public struct Outline: Equatable {
        let color: CGColor
        let width: CGFloat

        public init(_ color: CGColor, width: CGFloat = 1) {
            self.color = color
            self.width = width
        }
    }
    /// Outlines it, for one that takes a press or stands on its own
    /// Fill (#4528).
    public var outline: Outline? {
        didSet { if outline != oldValue { needsLayout = true } }
    }
    private var gateToken: NSObjectProtocol?
    /// Readable already, so the gate has the last word on its Fill.
    private(set) var stored = SpaceBarLook()
    private(set) var face = Face([])
    /// The last width asked for, and what it was measured for.
    private var known: Known?
    private struct Known {
        let face: Face
        let look: SpaceBarLook
        /// `BarFont.generation`: a font may come or go meanwhile.
        let fonts: Int
        let width: CGFloat
    }
    var measure: @MainActor (Face, SpaceBarLook) -> CGFloat =
        ShelfChipView.measured

    override public var isFlipped: Bool { true }

    override public init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        accentClip.wantsLayer = true
        accentClip.addSubview(accent)
        plate.content.addSubview(words)
        addSubview(plate)
        addSubview(accentClip)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Takes `face` in the stored `look`; the size it wants is
    /// `width(_:in:)` by the face's height.
    public func show(_ face: Face, look: SpaceBarLook) {
        let look = Self.readable(look, for: face)
        guard face != self.face || look != stored else { return }
        self.face = face
        stored = look
        needsLayout = true
    }

    /// The width `face` takes with nothing cut, in points on any
    /// screen. Asked for on every frame, so measured only for another
    /// face, look or set of installed fonts: the text costs most of a
    /// frame (#4528).
    public func width(_ face: Face, in look: SpaceBarLook) -> CGFloat {
        let fonts = BarFont.generation
        if let known, known.face == face, known.look == look,
            known.fonts == fonts
        {
            return known.width
        }
        let width = measure(face, look)
        known = Known(face: face, look: look, fonts: fonts, width: width)
        return width
    }

    private static func measured(
        _ face: Face,
        in look: SpaceBarLook
    ) -> CGFloat {
        let sizes = ShelfChipWords.sizes(of: face, shelf: look.shelf)
        return ceil(
            sizes.reduce(0) { $0 + $1.width }
                + gap * CGFloat(max(sizes.count - 1, 0))
                + 2 * padding(face)
        )
    }

    /// Its plate's, for an outline round it.
    public var cornerRadius: CGFloat {
        LiquidGlassGate.rendered(stored)
            .resolvedCornerRadius(forThickness: bounds.height)
    }

    private static func padding(_ face: Face) -> CGFloat {
        max(6, face.height * 0.5)
    }

    override public func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let look = LiquidGlassGate.rendered(stored)
        let radius = look.resolvedCornerRadius(forThickness: bounds.height)
        // A layer's own border draws over all it holds.
        layer?.cornerRadius = radius
        layer?.borderColor = outline?.color
        layer?.borderWidth = outline?.width ?? 0
        plate.frame = bounds
        plate.paint(look.shelf, radius: radius, sheen: look.sheen)
        words.frame = bounds.insetBy(dx: Self.padding(face), dy: 0)
        words.show(
            face,
            shelf: look.shelf,
            gap: Self.gap,
            ink: NSColor(kiwiHex: Self.ink(of: face, in: look))
        )
        accentClip.isHidden = !face.isCurrent
        accentClip.frame = bounds
        guard face.isCurrent else { return }
        BarAccent.paintIndicator(
            accent,
            in: accentClip,
            hex: look.highlightColor,
            style: look,
            radius: radius,
            corners: [
                .layerMinXMinYCorner, .layerMaxXMinYCorner,
                .layerMinXMaxYCorner, .layerMaxXMaxYCorner,
            ]
        )
    }

    private static func ink(of face: Face, in look: SpaceBarLook) -> String {
        face.isCurrent ? look.activeItemColor : look.itemColor
    }

    /// `look` with a Fill `face` still reads on over any picture: at
    /// least `leastFill` of it, even across the chip. A faint Fill as
    /// light or as dark as the ink, or no colour at all, becomes the
    /// black or white the ink stands out from.
    static func readable(
        _ look: SpaceBarLook,
        for face: Face
    ) -> SpaceBarLook {
        var look = look
        look.shelf.fillFade = 0
        let own = HexColor.parse(look.fillColor)
        let alpha = own?.alpha ?? 0
        guard alpha < leastFill else { return look }
        let ground = NSColor(kiwiHex: ink(of: face, in: look))
            .contrastingGlyph
        let plain = ground == .white ? 1.0 : 0.0
        func fill(_ red: Double, _ green: Double, _ blue: Double) -> String {
            HexColor.RGBA(
                red: red,
                green: green,
                blue: blue,
                alpha: leastFill
            ).hexString(alwaysAlpha: true)
        }
        look.shelf.fillColor = fill(plain, plain, plain)
        guard let own, alpha > 0 else { return look }
        let hue = fill(own.red, own.green, own.blue)
        if NSColor(kiwiHex: hue).contrastingGlyph != ground {
            look.shelf.fillColor = hue
        }
        return look
    }

    /// Redraws when Reduce transparency or Increase Contrast flips.
    override public func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            dropGate()
        } else if gateToken == nil {
            gateToken = LiquidGlassGate.observe { [weak self] in
                self?.needsLayout = true
            }
        }
    }

    private func dropGate() {
        guard let gateToken else { return }
        NSWorkspace.shared.notificationCenter.removeObserver(gateToken)
        self.gateToken = nil
    }

    isolated deinit { dropGate() }

    /// Never the pointer's: a press acts on what is beneath.
    override public func hitTest(_ point: NSPoint) -> NSView? { nil }
}
