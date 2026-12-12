import AppKit

/// One plate's face (#3808): a solid fill wearing KiwiShelf's
/// Fill, the app's icon and the window's title, the icon alone
/// under `iconOnlyWidth`, and the window's close and minimize
/// buttons where they fit (#3854). No window snapshot, which would
/// need Screen Recording. A press elsewhere focuses the real
/// window; VoiceOver reads the plate as a button named by the
/// window's title, the two buttons its custom actions.
@MainActor
final class CellPlateView: NSView {
    /// Below this width the title is dropped and the icon stays.
    static let iconOnlyWidth: CGFloat = 96
    static let cornerRadius: CGFloat = 10

    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    let buttons = CellPlateButtons(frame: .zero)
    var onPress: () -> Void = {}
    /// A press on one of the window's buttons.
    var onButton: (CellPlateButtons.Button) -> Void = { _ in } {
        didSet { buttons.onPress = onButton }
    }

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = Self.cornerRadius
        layer?.masksToBounds = true
        icon.imageScaling = .scaleProportionallyUpOrDown
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        label.font = .systemFont(ofSize: NSFont.systemFontSize)
        label.setAccessibilityElement(false)
        icon.setAccessibilityElement(false)
        addSubview(icon)
        addSubview(label)
        addSubview(buttons)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    /// Built at each read, so a language change reaches VoiceOver.
    override func accessibilityCustomActions()
        -> [NSAccessibilityCustomAction]?
    {
        [
            action(.close, L("cell_plate.close.ax", "Close")),
            action(.minimize, L("cell_plate.minimize.ax", "Minimize")),
        ]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Dresses the face: `fill` behind, `image` and `title` on it.
    func dress(title: String, image: NSImage?, fill: NSColor) {
        layer?.backgroundColor = fill.cgColor
        let light = fill.usingColorSpace(.sRGB)?.wantsLightInk == true
        label.textColor = light ? .white : .black
        buttons.lightInk = light
        label.stringValue = title
        icon.image = image
        setAccessibilityLabel(title)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let side = min(64, max(16, min(bounds.width, bounds.height) * 0.4))
        let titled =
            bounds.width >= Self.iconOnlyWidth
            && bounds.height >= side + 32
        label.isHidden = !titled
        let block = titled ? side + 8 + 20 : side
        let top = (bounds.height - block) / 2
        icon.frame = CGRect(
            x: (bounds.width - side) / 2,
            y: top,
            width: side,
            height: side
        )
        label.frame = CGRect(
            x: 8,
            y: top + side + 8,
            width: max(0, bounds.width - 16),
            height: 20
        )
        let pair = CellPlateButtons.frame(on: bounds.size, icon: icon.frame)
        buttons.isHidden = pair == nil
        if let pair { buttons.frame = pair }
    }

    private func action(
        _ button: CellPlateButtons.Button,
        _ name: String
    ) -> NSAccessibilityCustomAction {
        NSAccessibilityCustomAction(name: name) { [weak self] in
            self?.onButton(button)
            return true
        }
    }

    override func mouseDown(with event: NSEvent) { onPress() }

    override func accessibilityPerformPress() -> Bool {
        onPress()
        return true
    }
}
