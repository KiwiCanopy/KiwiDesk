import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A number field writes only what was typed into it: a value the
/// row cannot reach, set by Lua or the CLI, survives the field being
/// focused and left (#4385).
///
/// Main-actor spend: one hosted row in an offscreen window per test,
/// run-loop spins until each awaited state.
@Suite("A number field writes only an edit (#4385)", .serialized)
@MainActor
struct StepperRowCommitTests {
    private final class Stored {
        var value: Int
        var writes = 0
        init(_ value: Int) { self.value = value }
    }

    private struct Hosted {
        let stored: Stored
        let model: SettingsModel
        let window: NSWindow
        let editor: NSTextView
    }

    /// A row over 1…10 holding `value`, its field focused.
    private func focused(_ value: Int) throws -> Hosted {
        let stored = Stored(value)
        let model = makeTestModel()
        let row = StepperRow(
            label: "Master count",
            value: Binding(
                get: { stored.value },
                set: {
                    stored.writes += 1
                    stored.value = $0
                }
            ),
            in: 1...10
        )
        .environment(\.settingsCommitScope, ObjectIdentifier(model))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 80),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        let host = NSHostingView(rootView: row)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        spin { Self.field(in: host) != nil }
        let field = try #require(Self.field(in: host))
        #expect(field.stringValue == "\(value)")
        #expect(window.makeFirstResponder(field))
        spin { (window.firstResponder as? NSTextView)?.isFieldEditor == true }
        let editor = try #require(window.firstResponder as? NSTextView)
        settle()
        return Hosted(
            stored: stored,
            model: model,
            window: window,
            editor: editor
        )
    }

    /// Types `text` over the field and commits it, as a Save does.
    private func commit(_ text: String?, in hosted: Hosted) {
        if let text {
            hosted.editor.selectAll(nil)
            hosted.editor.insertText(
                text,
                replacementRange: hosted.editor.selectedRange()
            )
            settle()
        }
        hosted.model.commitFocusedField()
        settle()
    }

    @Test("an untouched value past the row's limit stays")
    func untouchedValueStays() throws {
        let hosted = try focused(12)
        defer { hosted.window.orderOut(nil) }
        commit(nil, in: hosted)
        #expect(hosted.stored.writes == 0)
        #expect(hosted.stored.value == 12)
        // The same request does reach this field: a typed number
        // past the limit is written at the limit.
        commit("15", in: hosted)
        #expect(hosted.stored.value == 10)
    }

    @Test("leaving the field writes nothing either")
    func blurStays() throws {
        let hosted = try focused(12)
        defer { hosted.window.orderOut(nil) }
        #expect(hosted.window.makeFirstResponder(nil))
        settle()
        #expect(hosted.stored.writes == 0)
        // Losing focus does commit: a typed number is written.
        let typed = try focused(12)
        defer { typed.window.orderOut(nil) }
        typed.editor.selectAll(nil)
        typed.editor.insertText(
            "15",
            replacementRange: typed.editor.selectedRange()
        )
        settle()
        #expect(typed.window.makeFirstResponder(nil))
        settle()
        #expect(typed.stored.value == 10)
    }

    private static let hangGuard: TimeInterval = 30

    private func spin(until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(Self.hangGuard)
        while !done(), Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
    }

    /// Runs the main run loop until a pass handles no source; the
    /// deadline only bounds a hang, and records it.
    private func settle() {
        let deadline = Date().addingTimeInterval(Self.hangGuard)
        while Date() < deadline {
            let result = CFRunLoopRunInMode(.defaultMode, 0, true)
            if result != .handledSource { return }
        }
        Issue.record("the main run loop never went idle")
    }

    private static func field(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        for sub in view.subviews {
            if let found = field(in: sub) { return found }
        }
        return nil
    }
}
