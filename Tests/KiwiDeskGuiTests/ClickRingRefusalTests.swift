import AppKit
import Combine
import SwiftUI
import Testing

@testable import KiwiDesk

/// A click that moves focus from a control to the container around it
/// leaves no ring on the container (#4152). Hosted, since the claim is
/// what SwiftUI's own focus reports: the container's `.focused($x)`
/// stays true across that move, and turns true for a field inside.
///
/// Main-actor spend: three small offscreen windows, polled by awaited
/// 20 ms sleeps.
@Suite("A click leaves no ring on a container", .serialized)
@MainActor
struct ClickRingRefusalTests {
    private final class Desk: ObservableObject {
        /// Whether the control inside holds the focus.
        @Published var inside = false
        /// Whether the text field inside holds it.
        @Published var typing = false
        /// Counts the asks to drop the container's own focus.
        @Published var drops = 0
        var clicking = false
        var container: Bool?
        var child = false
        var field = false
        var refusals = 0
    }

    private struct Container: View {
        @ObservedObject var desk: Desk
        @FocusState private var container: Bool
        @FocusState private var child: Bool
        @FocusState private var field: Bool
        @State private var text = "text"

        var body: some View {
            VStack {
                // `.edit` takes the focus on every Mac; a button takes
                // it only with Keyboard navigation on, which is off by
                // default (System Settings ▸ Keyboard).
                Text("inside").focusable(interactions: .edit)
                    .focused($child)
                TextField("field", text: $text).focused($field)
            }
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
            .onChange(of: field) { _, now in desk.field = now }
            .onChange(of: desk.inside) { _, now in
                // Outward, as a click on the container moves it.
                if now { child = true } else { container = true }
            }
            .onChange(of: desk.typing) { _, now in field = now }
            .onChange(of: desk.drops) { container = false }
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

    /// From no focus at all, where the container's own binding turns
    /// true with the field: a refusal read there takes the caret from
    /// the field the click aimed at (#1279, #1309).
    @Test("a click into a field inside keeps its caret")
    func clickInward() async {
        let desk = Desk()
        let window = host(desk)
        defer { window.orderOut(nil) }
        #expect(await settles { desk.container == true })
        desk.drops += 1
        #expect(await settles { desk.container == false })
        desk.clicking = true
        desk.typing = true
        #expect(await settles { desk.field })
        #expect(await settles { desk.container == true })
        try? await Task.sleep(for: .milliseconds(100))
        #expect(desk.field)
        #expect(desk.refusals == 0)
    }

    @Test("every container hosts it inside its focus")
    func wiring() throws {
        for (file, chain) in [
            (
                "SettingsView+Detail.swift",
                // Above the focus shape, which it must not widen.
                ".background{ClickRingRefusal{contentFocused=false}}"
                    + ".contentShape(.focusEffect,"
            ),
            (
                "Components/Screens/SpaceAssignmentChip.swift",
                ".background{ClickRingRefusal{focused=false}}"
                    + ".focusable().focused($focused)"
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
