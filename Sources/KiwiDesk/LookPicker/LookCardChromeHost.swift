import AppKit
import KiwiDeskCore
import SwiftUI

/// Hosts a Core view a look card draws over its windows — the live
/// shelf or the live rings (#3777, #1645) — scaled from the screen
/// below the menu bar onto the card.
struct LookCardChromeHost: NSViewRepresentable {
    let view: NSView
    /// The screen size the view's bounds stand for.
    let screen: CGSize

    func makeNSView(context: Context) -> LookCardChromeFrame {
        LookCardChromeFrame()
    }

    func updateNSView(_ frame: LookCardChromeFrame, context: Context) {
        frame.show(view, screen: screen)
    }
}

/// Holds one Core view at the card's size, its bounds the
/// screen's, so it draws at the windows' scale.
final class LookCardChromeFrame: NSView {
    private var shown: NSView?
    private var screen: CGSize = .zero

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ next: NSView, screen: CGSize) {
        self.screen = screen
        if next !== shown {
            shown?.removeFromSuperview()
            shown = next
            addSubview(next)
        }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard let shown else { return }
        shown.frame = bounds
        shown.bounds = CGRect(origin: .zero, size: screen)
    }
}
