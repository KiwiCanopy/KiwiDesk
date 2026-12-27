import AppKit
import Testing

@testable import KiwiDesk

/// When a new filled button may take the focus (#4305): the ring's
/// own jump is SwiftUI's and was read on a device; this holds the
/// two answers the footer asks for.
@Suite("Update footer focus (#4305)")
@MainActor
struct FocusRingWindowTests {
    @Test("free until a control in the window holds the focus")
    func freeUntilHeld() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        let reader = FocusRingWindow.Reader()
        #expect(!reader.isFree, "no window answers for none")
        let view = NSView()
        let field = NSTextField(string: "x")
        let content = try #require(window.contentView)
        content.addSubview(view)
        content.addSubview(field)
        reader.view = view
        #expect(window.makeFirstResponder(nil))
        #expect(reader.isFree)
        #expect(window.makeFirstResponder(field))
        #expect(!reader.isFree)
    }

    @Test("only the steps that ask draw the filled button")
    func stepsWithAButton() {
        let asking: [UpdateWindowPhase] = [
            .found, .ready, .failed(.download),
        ]
        let working: [UpdateWindowPhase] = [
            .downloading(received: 0, expected: nil), .preparing,
            .installing,
        ]
        #expect(asking.map(\.hasPrimary) == [true, true, true])
        #expect(working.map(\.hasPrimary) == [false, false, false])
    }
}
