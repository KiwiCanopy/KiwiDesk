// The window subject the desk tools open (#4203): a plain AppKit app
// the run builds and owns, so no check ever drives one of the
// owner's apps. `scripts/desk-subject` compiles it into a bundle.
//
// Usage: <executable> --windows <n> --report <file>
//
// Opens n titled windows, then writes their window numbers, one per
// line, to <file> by rename, so a reader never sees half a list. It
// keeps no documents and restores nothing, so a TERM loses nothing.
import AppKit

func argument(_ name: String) -> String? {
    let args = CommandLine.arguments
    guard let i = args.firstIndex(of: name), i + 1 < args.count else {
        return nil
    }
    return args[i + 1]
}

let count = Int(argument("--windows") ?? "1") ?? 1
let report = argument("--report")
let pid = ProcessInfo.processInfo.processIdentifier

final class Subject: NSObject, NSApplicationDelegate {
    var windows: [NSWindow] = []

    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.activate(ignoringOtherApps: true)
        for k in 1...max(count, 1) {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 480, height: 320),
                styleMask: [
                    .titled, .closable, .resizable,
                    .miniaturizable,
                ],
                backing: .buffered,
                defer: false
            )
            window.title = "Subject \(pid).\(k)"
            window.isRestorable = false
            window.isReleasedWhenClosed = false
            window.cascadeTopLeft(
                from: NSPoint(
                    x: 80 + 24 * k,
                    y: 640 - 24 * k
                )
            )
            window.makeKeyAndOrderFront(nil)
            windows.append(window)
        }
        // One run-loop turn, so each window has its number on screen.
        DispatchQueue.main.async { self.writeReport() }
    }

    func writeReport() {
        guard let report else { return }
        let text = windows.map { "\($0.windowNumber)\n" }.joined()
        let temp = report + ".part"
        guard
            (try? text.write(
                toFile: temp,
                atomically: false,
                encoding: .utf8
            )) != nil
        else { return }
        rename(temp, report)
    }

    func applicationShouldTerminateAfterLastWindowClosed(
        _ app: NSApplication
    ) -> Bool { true }

    func applicationSupportsSecureRestorableState(
        _ app: NSApplication
    ) -> Bool { false }
}

let app = NSApplication.shared
let delegate = Subject()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
