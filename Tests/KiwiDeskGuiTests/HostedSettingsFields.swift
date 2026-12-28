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
/// row shows it (#4426). So no wait proves it: a test reads from a
/// commit that the field was reached, acts in the same turn, and
/// starts over when it was not (`retrying`).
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

    /// `wait` is what `retrying` hands its attempt.
    func focus(_ index: Int = 0, wait: TimeInterval) {
        window.makeFirstResponder(fields[index])
        Self.pass(wait)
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
    /// not reached, so nothing was tested. A field that answered
    /// wrongly was reached: return it, and judge it outside.
    /// Each attempt is handed a longer wait for the focus than the
    /// one before.
    static func retrying<T>(
        _ attempt: (_ wait: TimeInterval) throws -> T?
    ) throws -> T {
        var wait = 0.01
        let deadline = Date().addingTimeInterval(hangGuard)
        repeat {
            let answer = try autoreleasepool { try attempt(wait) }
            if let answer { return answer }
            wait = min(wait * 2, 1)
        } while Date() < deadline
        Issue.record("no attempt reached the field")
        throw CancellationError()
    }

    static func spin(until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(hangGuard)
        while !done(), Date() < deadline { pass() }
    }

    static func pass(_ length: TimeInterval = 0.01) {
        RunLoop.main.run(until: Date().addingTimeInterval(length))
    }

    private static func fields(in view: NSView) -> [NSTextField] {
        if let field = view as? NSTextField, field.isEditable {
            return [field]
        }
        return view.subviews.flatMap { fields(in: $0) }
    }
}
