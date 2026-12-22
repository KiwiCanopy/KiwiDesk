// Spike for #4167, never merged. A native paste target of our own:
// one text view, first responder, its text written to the file
// named by its first argument on every change.
import AppKit

let out =
    CommandLine.arguments.dropFirst().first
    ?? "/tmp/pastetarget.txt"

final class Watcher: NSObject, NSTextViewDelegate {
    func textDidChange(_ note: Notification) {
        guard let view = note.object as? NSTextView else { return }
        try? view.string.write(toFile: out, atomically: true, encoding: .utf8)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let window = NSWindow(
    contentRect: NSRect(x: 400, y: 400, width: 420, height: 160),
    styleMask: [.titled, .closable],
    backing: .buffered,
    defer: false
)
window.title = "PasteTarget (spike #4167)"
let view = NSTextView(frame: window.contentLayoutRect)
let watcher = Watcher()
view.delegate = watcher
window.contentView = view
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(view)
app.activate(ignoringOtherApps: true)
app.run()
