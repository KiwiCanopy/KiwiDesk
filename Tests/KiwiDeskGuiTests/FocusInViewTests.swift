import AppKit
import Combine
import SwiftUI
import Testing

@testable import KiwiDesk

/// Keyboard focus stays in view on a Settings page, clear of the save
/// pill (#4429, #4430). Main-actor spend: two deferred windows that
/// are never shown, each with a page of text fields. A drawn control
/// (`SettingsSlider`, `SegmentedPicker`) is first responder in a key
/// window only (macOS 27.3, 2026-12-28), so it is a device check.
@Suite("Focus stays in view (#4429)", .serialized)
@MainActor
struct FocusInViewTests {
    private func origin(_ rect: CGRect) -> CGFloat {
        FocusInViewProbe.origin(
            showing: rect,
            top: 100,
            bottom: 500,
            from: 100
        )
    }

    @Test("a control in view moves nothing")
    func inViewStays() {
        #expect(origin(CGRect(x: 0, y: 200, width: 50, height: 20)) == 100)
        #expect(origin(CGRect(x: 0, y: 480, width: 50, height: 20)) == 100)
    }

    @Test("a control past an edge comes just inside it")
    func pastTheEdge() {
        #expect(origin(CGRect(x: 0, y: 490, width: 50, height: 20)) == 110)
        #expect(
            origin(CGRect(x: 0, y: 60, width: 50, height: 20))
                == 60 - SettingsMetrics.paneInset
        )
        // Taller than the room: its top shows.
        #expect(
            origin(CGRect(x: 0, y: 300, width: 50, height: 900))
                == 300 - SettingsMetrics.paneInset
        )
    }

    @Test("a press marks the pointer until Tab or a statement")
    func source() {
        let source = FocusSource()
        #expect(!source.isPointer)
        source.took(.leftMouseDown)
        #expect(source.isPointer && source.isPressing)
        // Escape closes the popover the click opened (#4427).
        source.took(.keyDown, key: 53)
        source.took(.scrollWheel)
        #expect(source.isPointer)
        source.took(.keyDown, key: 48)
        #expect(!source.isPointer)
        source.took(.rightMouseDown)
        source.stated()
        #expect(!source.isPointer)
        #expect(source.inputs == 5)
    }

    private final class Rows: ObservableObject {
        @Published var above = 0
    }

    private struct Page: View {
        @ObservedObject var rows: Rows

        var body: some View {
            ScrollView {
                VStack(spacing: 20) {
                    ForEach(0..<rows.above, id: \.self) { _ in
                        Text("Space").frame(height: 60)
                    }
                    ForEach(0..<40, id: \.self) { _ in
                        TextField("", text: .constant("x"))
                    }
                }
                .settingsPageBottom()
            }
        }
    }

    /// Lets SwiftUI lay out, then the probe answer. Its answer waits
    /// on the main queue, which a run loop spun inside a main-actor
    /// test never drains: only an await does, and in order.
    private func settle() async {
        for _ in 0..<5 {
            HostedSettingsFields.pass(0)
            await withCheckedContinuation { turn in
                DispatchQueue.main.async { turn.resume() }
            }
        }
    }

    private func all<V: NSView>(_ type: V.Type, in view: NSView) -> [V] {
        ((view as? V).map { [$0] } ?? [])
            + view.subviews.flatMap { all(type, in: $0) }
    }

    /// Whether `field` stands between the page's top and the pill.
    private func isClear(_ field: NSView, in scroll: NSScrollView) -> Bool {
        let shown = scroll.contentView.bounds
        let rect = field.convert(field.bounds, to: scroll.documentView)
        return rect.minY >= shown.minY
            && rect.maxY <= shown.maxY - SettingsMetrics.savePillClearance
    }

    /// A caption's link has no scroll view of its own; an editor does.
    @Test("hosted text stands for itself, an editor for its scroller")
    func hostedText() {
        let page = NSScrollView()
        page.documentView = NSView()
        let caption = NSTextView()
        page.documentView?.addSubview(caption)
        #expect(FocusInViewProbe.view(holding: caption) === caption)
        let scroller = NSScrollView()
        let editor = NSTextView()
        scroller.documentView = editor
        page.documentView?.addSubview(scroller)
        #expect(FocusInViewProbe.view(holding: editor) === scroller)
    }

    private struct Hosted {
        let window: NSWindow
        let rows: Rows
        let host: NSView
        let scroll: NSScrollView
        let fields: [NSTextField]
    }

    private func hosted() async throws -> Hosted {
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 400, height: 400),
            styleMask: .titled,
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        let rows = Rows()
        let host = NSHostingView(rootView: Page(rows: rows))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        await settle()
        let scroll = try #require(
            all(NSScrollView.self, in: host).first
        )
        let fields = all(NSTextField.self, in: host)
        #expect(fields.count == 40)
        return Hosted(
            window: window,
            rows: rows,
            host: host,
            scroll: scroll,
            fields: fields
        )
    }

    /// Judges a field below the pill on a fresh page. A window of
    /// another suite can take the focus at any await, and the page
    /// then rightly holds nothing (#4426): nil says so, and the next
    /// page starts over.
    private func judging<T>(
        _ attempt: @MainActor (Hosted, NSTextField) async throws -> T?
    ) async throws -> T {
        for _ in 0..<20 {
            let page = try await hosted()
            defer { page.window.close() }
            let field = try #require(
                page.fields.first { !isClear($0, in: page.scroll) }
            )
            if let answer = try await attempt(page, field) {
                return answer
            }
        }
        Issue.record("no field kept its focus")
        throw CancellationError()
    }

    @Test("a page follows focus, and holds it while the page grows")
    func pageFollows() async throws {
        let seen = try await judging { page, field in
            let scroll = page.scroll
            page.window.makeFirstResponder(field)
            await settle()
            guard field.currentEditor() != nil else {
                return (follows: Bool, holds: Bool, moved: Bool)?.none
            }
            let follows = isClear(field, in: scroll)
            // A new lineup's Spaces join the list above it (#4430).
            let before = scroll.contentView.bounds.minY
            page.rows.above = 10
            page.host.layoutSubtreeIfNeeded()
            await settle()
            guard field.currentEditor() != nil else { return nil }
            return (
                follows: follows,
                holds: isClear(field, in: scroll),
                moved: scroll.contentView.bounds.minY > before
            )
        }
        #expect(seen.follows)
        #expect(seen.holds)
        #expect(seen.moved)
    }

    /// A click on what is in sight moves nothing, though the pill
    /// covers part of it.
    @Test("focus from a press leaves the page alone")
    func pressMovesNothing() async throws {
        defer { FocusSource.shared.stated() }
        let stayed = try await judging { page, field in
            let before = page.scroll.contentView.bounds.minY
            FocusSource.shared.took(.leftMouseDown)
            page.window.makeFirstResponder(field)
            await settle()
            return field.currentEditor() == nil
                ? nil : page.scroll.contentView.bounds.minY == before
        }
        #expect(stayed)
        let monitor = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Settings/ClickAwayResignsFocus.swift"
            )
        )
        .filter { !$0.isWhitespace }
        #expect(
            monitor.contains(
                "matching:FocusSource.watched){[weakwindow]eventin"
                    + "FocusSource.shared.took(event)"
            )
        )
    }
}
