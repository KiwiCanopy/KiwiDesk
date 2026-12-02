import AppKit

/// What a look picker card draws over its windows (#3777): a view
/// whose bounds are the screen below the menu bar, drawn at
/// whatever size its frame takes, so the card scales it as it
/// scales the windows. Inert: it takes no press, and the bars'
/// hover asks the window's hit test, which passes it by.
@MainActor
public class LookCardChromeView: NSView {
    /// The screen below the menu bar, AX: the rect the bounds stand
    /// for (`LookCardDesk.screen`).
    public let screen: CGRect

    init(screen: CGRect) {
        self.screen = screen
        super.init(frame: CGRect(origin: .zero, size: screen.size))
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    public override var isFlipped: Bool { true }

    public override func hitTest(_ point: NSPoint) -> NSView? { nil }

    public override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        bounds = CGRect(origin: .zero, size: screen.size)
    }

    /// `rect`, AX, in this view's coordinates.
    func local(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -screen.minX, dy: -screen.minY)
    }
}
