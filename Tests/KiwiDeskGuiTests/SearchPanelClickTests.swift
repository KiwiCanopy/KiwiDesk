import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// The sidebar's search results draw past the sidebar, and a press on
/// one leaves the focus in the field until its click lands (#4280):
/// measured in the app, the window's monitor dropped the focus on the
/// press and the panel left before the button came up.
@Suite("Search panel clicks (#4280)", .serialized)
@MainActor
struct SearchPanelClickTests {
    /// A window with an editor along its foot and a 100 × 40 keeper,
    /// moved 60 pt down as the results panel is by its offset.
    private static func window() -> (NSWindow, NSTextView) {
        let window = NSWindow(
            contentRect: NSRect(x: -9000, y: -9000, width: 300, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let host = NSHostingView(
            rootView: Color.clear
                .frame(width: 100, height: 40)
                .background { ClickKeepsFieldFocus() }
                .offset(y: 60)
                .frame(width: 300, height: 200, alignment: .topLeading)
        )
        host.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        let editor = NSTextView(
            frame: NSRect(x: 0, y: 0, width: 300, height: 20)
        )
        let content = NSView(frame: host.frame)
        content.addSubview(host)
        content.addSubview(editor)
        window.contentView = content
        content.layoutSubtreeIfNeeded()
        return (window, editor)
    }

    /// Whether the editor keeps the focus through a press `top` pt
    /// under the content's top.
    private static func keeps(
        _ x: CGFloat,
        top: CGFloat,
        _ window: NSWindow,
        _ editor: NSTextView
    ) -> Bool {
        window.makeFirstResponder(editor)
        FocusResignMonitorView.resignIfClickOutsideEditor(
            window,
            at: NSPoint(x: x, y: 200 - top)
        )
        return window.firstResponder === editor
    }

    @Test("a press on the panel keeps the focus, one beside it does not")
    func pressKeepsFocus() async {
        let (window, editor) = Self.window()
        defer { window.close() }
        #expect(
            await pollUntil { Self.keeps(50, top: 80, window, editor) }
        )
        #expect(Self.keeps(50, top: 190, window, editor))
        // Where the panel would stand without its offset.
        #expect(!Self.keeps(50, top: 20, window, editor))
        #expect(!Self.keeps(200, top: 80, window, editor))
        // Another window's panel holds nothing here.
        let (other, editing) = Self.window()
        defer { other.close() }
        window.contentView = NSView()
        #expect(
            await pollUntil { Self.keeps(50, top: 80, other, editing) }
        )
        let plain = NSTextView(frame: NSRect(x: 0, y: 0, width: 9, height: 9))
        window.contentView?.addSubview(plain)
        #expect(!Self.keeps(50, top: 80, window, plain))
    }

    @Test("the results panel is a keeper, over its whole card")
    func panelKeeps() throws {
        let panel = try Self.source("HeaderSearch+Results.swift")
        #expect(
            panel.contains(
                ".background{ClickKeepsFieldFocus()}.offset(y:40)"
            )
        )
        let monitor = try Self.source("ClickAwayResignsFocus.swift")
        #expect(
            monitor.contains(
                "Self.resignIfClickOutsideEditor(window,"
                    + "at:event.locationInWindow)"
            )
        )
    }

    private static func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        )
        .split(whereSeparator: \.isWhitespace)
        .joined()
    }

    /// `glassChrome` clips what it wraps, so the sidebar wears it as a
    /// background and only the scrolled rows are clipped.
    @Test("the sidebar's glass lies under its content")
    func glassIsAGround() throws {
        let sidebar = try Self.source("SettingsSidebar.swift")
        let start = try #require(sidebar.range(of: "varbody:someView{"))
        let end = try #require(
            sidebar.range(
                of: ".background{ground}",
                range: start.upperBound..<sidebar.endIndex
            )
        )
        let content = sidebar[start.upperBound..<end.lowerBound]
        #expect(content.contains("searchEntry"))
        #expect(!content.contains("glassChrome("))
        #expect(content.contains("}.clipShape(scrolledShape)}"))
        #expect(content.components(separatedBy: "clipShape(").count == 2)
        #expect(
            sidebar.contains("varground:someView{Color.clear.glassChrome(")
        )
    }
}
