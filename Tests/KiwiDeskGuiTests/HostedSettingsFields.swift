import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// Settings rows hosted in an offscreen window, for tests that type
/// into a field and ask it to commit.
///
/// A field answers a commit request only while SwiftUI holds its
/// focus state true. That follows the first responder a run loop
/// pass later, another window can take it, and nothing outside the
/// row shows it (#4426). So no wait proves it: a test types and
/// requests with no pass in between, reads from a written value that
/// the field was reached, and starts over when it was not
/// (`retrying`).
@MainActor
struct HostedSettingsFields {
    let model: SettingsModel
    let window: NSWindow
    let host: NSView
    let fields: [NSTextField]

    /// Hosts `rows`, answering `model`, and waits for `count` fields.
    init(
        _ rows: some View,
        count: Int = 1,
        model: SettingsModel
    ) throws {
        self.model = model
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 80),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        let host = NSHostingView(
            rootView: rows.environment(
                \.settingsCommitScope,
                ObjectIdentifier(model)
            )
        )
        self.host = host
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        Self.spin { Self.fields(in: host).count == count }
        fields = Self.fields(in: host)
        try #require(fields.count == count)
    }

    func focus(_ index: Int = 0) {
        window.makeFirstResponder(fields[index])
        Self.pass()
    }

    /// Types `text` over the focused field's; nothing when no field
    /// is being edited.
    func type(_ text: String) {
        guard let editor = window.firstResponder as? NSTextView
        else { return }
        editor.selectAll(nil)
        editor.insertText(
            text,
            replacementRange: editor.selectedRange()
        )
    }

    /// The commit request itself: `commitFocusedField` sends one per
    /// run loop turn, and a proof needs two in one turn.
    func request() {
        NotificationCenter.default.post(
            name: .settingsCommitField,
            object: model
        )
    }

    /// Only a genuine hang reaches it (tests.md ▸ Async tests).
    private static let hangGuard: TimeInterval = 30

    /// Runs `attempt` until it answers: nil says that the field was
    /// not reached, so nothing was tested.
    static func retrying<T>(_ attempt: () throws -> T?) throws -> T {
        let deadline = Date().addingTimeInterval(hangGuard)
        repeat {
            if let answer = try attempt() { return answer }
        } while Date() < deadline
        Issue.record("no attempt reached the field")
        throw CancellationError()
    }

    static func spin(until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(hangGuard)
        while !done(), Date() < deadline { pass() }
    }

    static func pass() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }

    private static func fields(in view: NSView) -> [NSTextField] {
        if let field = view as? NSTextField, field.isEditable {
            return [field]
        }
        return view.subviews.flatMap { fields(in: $0) }
    }
}
