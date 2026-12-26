import AppKit
import SwiftUI

/// Tells a view whether anything in its own window holds the
/// keyboard focus, which `FocusState` cannot say of a control it
/// does not name (#4305).
struct FocusRingWindow: NSViewRepresentable {
    @MainActor
    final class Reader {
        weak var view: NSView?

        /// Whether the focus rests on no control: the window itself
        /// is the first responder then (macOS 27.3).
        var isFree: Bool {
            guard let window = view?.window else { return false }
            return window.firstResponder === window
        }
    }

    let reader: Reader

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        reader.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        reader.view = view
    }
}
