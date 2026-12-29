import AppKit
import SwiftUI

/// Scrolls a page so the control that takes keyboard focus stands
/// clear of the save pill and the window's edges (#4429, #4430).
/// macOS scrolls no SwiftUI page to a control Tab reaches. It stands
/// in the page's scroll content (`SettingsPageBottom`), so it follows
/// that page's own controls and nothing in the sidebar or a popover.
struct FocusInView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { FocusInViewProbe() }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

final class FocusInViewProbe: NSView {
    private var focus: NSKeyValueObservation?
    /// The input count focus last landed at; nil after a click, which
    /// aims at what it sees and moves nothing.
    private var landed: Int?
    private var pending = false

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        focus = nil
        NotificationCenter.default.removeObserver(self)
        guard let window, let page = enclosingScrollView?.documentView
        else { return }
        focus = window.observe(\.firstResponder) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.focusMoved() }
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(pageResized),
            name: NSView.frameDidChangeNotification,
            object: page
        )
    }

    private func focusMoved() {
        landed = nil
        guard !FocusSource.shared.isPressing else { return }
        landed = FocusSource.shared.inputs
        schedule()
    }

    @objc private func pageResized() { schedule() }

    /// A turn later, the field editor has its field and the page its
    /// layout.
    private func schedule() {
        guard landed != nil, !pending else { return }
        pending = true
        DispatchQueue.main.async { [weak self] in
            self?.pending = false
            self?.follow()
        }
    }

    /// Holds through a growing page until the user's next input.
    private func follow() {
        guard landed == FocusSource.shared.inputs,
            let scroll = enclosingScrollView,
            let page = scroll.documentView,
            let held = Self.view(holding: window?.firstResponder),
            held !== scroll, held.isDescendant(of: scroll)
        else { return }
        let clip = scroll.contentView
        let shown = clip.bounds
        let y = Self.origin(
            showing: held.convert(held.bounds, to: page),
            top: shown.minY + clip.contentInsets.top,
            bottom: shown.maxY - SettingsMetrics.savePillClearance,
            from: shown.minY
        )
        guard y != shown.minY else { return }
        var target = shown
        target.origin.y = y
        clip.scroll(to: clip.constrainBoundsRect(target).origin)
        scroll.reflectScrolledClipView(clip)
    }

    /// The control behind `responder`: a field editor stands for its
    /// field, an editor for the scroll view that scrolls it. Hosted
    /// text with none of its own, as a caption's link, is the control.
    static func view(holding responder: NSResponder?) -> NSView? {
        guard let text = responder as? NSTextView else {
            return responder as? NSView
        }
        if text.isFieldEditor { return text.delegate as? NSView }
        let scroll = text.enclosingScrollView
        return scroll?.documentView === text ? scroll : text
    }

    /// The scroll origin that shows `rect` between `top` and `bottom`,
    /// starting `from` one that may already do. A rect taller than the
    /// room shows its top.
    static func origin(
        showing rect: CGRect,
        top: CGFloat,
        bottom: CGFloat,
        from y: CGFloat
    ) -> CGFloat {
        let head = rect.minY - SettingsMetrics.paneInset
        if head < top || rect.maxY - head > bottom - top {
            return y + head - top
        }
        return rect.maxY > bottom ? y + rect.maxY - bottom : y
    }
}
