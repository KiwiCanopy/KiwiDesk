import AppKit
import SwiftUI

/// Resigns first responder when clicking outside an active text field (#93).
/// Uses an `NSEvent` local monitor so unfocusable clicks trigger commits.
/// Its monitor also feeds `FocusSource`, from every window: a popover's
/// Tab counts.
struct ClickAwayResignsFocus: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        FocusResignMonitorView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Behind a panel its field's focus holds open: a press on it leaves
/// the focus in the field, or the panel goes before the click lands
/// (#4280).
struct ClickKeepsFieldFocus: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        FieldFocusKeeperView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

final class FieldFocusKeeperView: NSView {
    private static let mounted = NSHashTable<FieldFocusKeeperView>
        .weakObjects()

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            Self.mounted.remove(self)
        } else {
            Self.mounted.add(self)
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// `point` in `window`'s coordinates.
    static func holds(_ point: NSPoint, in window: NSWindow) -> Bool {
        mounted.allObjects.contains {
            $0.window === window
                && $0.convert($0.bounds, to: nil).contains(point)
        }
    }
}

/// Window-scoped monitor view for resigning text field focus.
final class FocusResignMonitorView: NSView {
    private var monitor: Any?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeMonitor()
        guard let window else { return }
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: FocusSource.watched
        ) { [weak window] event in
            FocusSource.shared.took(event)
            guard event.type == .leftMouseDown, let window,
                event.window === window
            else {
                return event
            }
            Self.resignIfClickOutsideEditor(
                window,
                at: event.locationInWindow
            )
            return event
        }
    }

    /// Resigns focus when a click occurs outside the active field editor.
    static func resignIfClickOutsideEditor(
        _ window: NSWindow,
        at point: NSPoint
    ) {
        guard let editor = window.firstResponder as? NSTextView
        else { return }
        let hit = window.contentView?.hitTest(point)
        if let hit, hit.isDescendant(of: editor) { return }
        if FieldFocusKeeperView.holds(point, in: window) { return }
        window.makeFirstResponder(nil)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private func removeMonitor() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
