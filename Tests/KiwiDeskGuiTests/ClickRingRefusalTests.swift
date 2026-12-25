import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// A click that moves focus from a control to the container around it
/// leaves no ring on the container (#4152). Hosted, since the claim is
/// what SwiftUI's own focus reports: the container's `.focused($x)`
/// stays true across that move.
///
/// Main-actor spend: three small offscreen windows, polled by awaited
/// 20 ms sleeps.
@Suite("A click leaves no ring on a container", .serialized)
@MainActor
struct ClickRingRefusalTests {
    private final class Desk: ObservableObject {
        /// Which control inside holds the focus; nil leaves it to the
        /// container.
        @Published var inside = false
        var clicking = false
        var container: Bool?
        var child = false
        var refusals = 0
    }

    private struct Container: View {
        @ObservedObject var desk: Desk
        @FocusState private var container: Bool
        @FocusState private var child: Bool

        var body: some View {
            Button("inside") {}
                .focused($child)
                .frame(width: 200, height: 200)
                .background {
                    ClickRingRefusal(isClick: { desk.clicking }) {
                        desk.refusals += 1
                        container = false
                    }
                }
                .focusable()
                .focused($container)
                .onChange(of: container, initial: true) { _, now in
                    desk.container = now
                }
                .onChange(of: child) { _, now in desk.child = now }
                .onChange(of: desk.inside) { _, now in child = now }
                .onAppear { container = true }
        }
    }

    private final class KeyWindow: NSWindow {
        override var canBecomeKey: Bool { true }
        override var isKeyWindow: Bool { true }
    }

    private func host(_ desk: Desk) -> NSWindow {
        let window = KeyWindow(
            contentRect: NSRect(x: -9000, y: -9000, width: 200, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Container(desk: desk))
        window.orderFrontRegardless()
        return window
    }

    private func settles(_ condition: () -> Bool) async -> Bool {
        await pollUntil(every: .milliseconds(20)) { condition() }
    }

    @Test("a click from a control inside is refused")
    func clickOutward() async {
        let desk = Desk()
        let window = host(desk)
        defer { window.orderOut(nil) }
        #expect(await settles { desk.container == true })
        desk.inside = true
        #expect(await settles { desk.child })
        // The trap: the container still reads focused.
        #expect(desk.container == true)
        #expect(desk.refusals == 0)
        desk.clicking = true
        desk.inside = false
        #expect(await settles { desk.container == false })
        #expect(desk.refusals == 1)
    }

    @Test("the keyboard keeps the container's focus")
    func keyboardOutward() async {
        let desk = Desk()
        let window = host(desk)
        defer { window.orderOut(nil) }
        #expect(await settles { desk.container == true })
        desk.inside = true
        #expect(await settles { desk.child })
        desk.inside = false
        #expect(await settles { !desk.child })
        try? await Task.sleep(for: .milliseconds(100))
        #expect(desk.container == true)
        #expect(desk.refusals == 0)
    }

    /// Focus on something inside is never the container's own, so a
    /// click into it is left alone.
    @Test("a click onto a control inside is left alone")
    func clickInward() async {
        let desk = Desk()
        let window = host(desk)
        defer { window.orderOut(nil) }
        #expect(await settles { desk.container == true })
        desk.clicking = true
        desk.inside = true
        #expect(await settles { desk.child })
        try? await Task.sleep(for: .milliseconds(100))
        #expect(desk.child)
        #expect(desk.refusals == 0)
    }

    @Test("both containers host it inside their focus")
    func wiring() throws {
        for (file, chain) in [
            (
                "SettingsView+Detail.swift",
                ".background{ClickRingRefusal{contentFocused=false}}"
                    + ".focusable().focused($contentFocused)"
            ),
            (
                "Components/Screens/ScreenAreaPane.swift",
                ".background{ClickRingRefusal{focused=false}}"
                    + ".focusable().focused($focused)"
            ),
        ] {
            let source = try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent("Sources/KiwiDesk/Settings/")
                    .appendingPathComponent(file)
            )
            .filter { !$0.isWhitespace }
            #expect(source.contains(chain), "\(file)")
        }
    }
}
