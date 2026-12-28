import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// A drawer held open by values that differ stays open on the edit
/// that makes them agree, or it closes under the pointer that is
/// dragging one of them (#4386).
///
/// Main-actor spend: two hosted cards in an offscreen window per
/// test, each polled by awaited 20 ms sleeps until its height holds.
@Suite("A held drawer stays open once its values agree (#4386)", .serialized)
@MainActor
struct MixedDrawerLatchTests {
    /// Polls that must read one height before it counts as laid out.
    private static let steadyPolls = 5

    /// The height `view` settles at.
    private func height<V: View>(of host: NSHostingView<V>) async -> CGFloat {
        var last: CGFloat = -1
        var steady = 0
        let settled = await pollUntil(every: .milliseconds(20)) {
            host.layoutSubtreeIfNeeded()
            let now = host.fittingSize.height
            steady = now == last ? steady + 1 : 0
            last = now
            return steady >= Self.steadyPolls
        }
        #expect(settled, "the card's height never settled")
        return last
    }

    private func hosted<V: View>(
        _ view: V
    ) -> (window: NSWindow, host: NSHostingView<some View>) {
        let host = NSHostingView(
            rootView: view.frame(width: 700)
                .environmentObject(LocalizationManager.shared)
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 1600),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = host
        return (window, host)
    }

    /// Hosts `view` while `differ` holds, lets `agree` make the
    /// values equal, and reads the card against one that met them
    /// equal, whose drawer is closed.
    private func check<V: View>(
        _ view: (SettingsModel) -> V,
        differ: (SettingsModel) -> Void,
        agree: (SettingsModel) -> Void
    ) async {
        let model = makeTestModel()
        differ(model)
        let held = hosted(view(model))
        defer { held.window.orderOut(nil) }
        _ = await height(of: held.host)
        agree(model)
        let after = await height(of: held.host)

        let fresh = makeTestModel()
        differ(fresh)
        agree(fresh)
        let closed = hosted(view(fresh))
        defer { closed.window.orderOut(nil) }
        let rest = await height(of: closed.host)
        // Two rows at the least, and no line of text is that tall.
        #expect(after > rest + 40, "held \(after) pt, closed \(rest) pt")
    }

    @Test("the outer gaps' drawer")
    func outerGaps() async {
        await check(
            { GapsEditor(model: $0) },
            differ: { $0.config.settings.gapsGlobal.outer.right += 10 },
            agree: {
                let outer = $0.config.settings.gapsGlobal.outer
                $0.config.settings.gapsGlobal.outer.right = outer.left
            }
        )
    }

    @Test("the inner gaps' drawer")
    func innerGaps() async {
        await check(
            { GapsEditor(model: $0) },
            differ: { $0.config.settings.gapsGlobal.inner.vertical += 10 },
            agree: {
                let inner = $0.config.settings.gapsGlobal.inner
                $0.config.settings.gapsGlobal.inner.vertical =
                    inner.horizontal
            }
        )
    }

    @Test("the minimum window sizes' drawer")
    func minimumSizes() async {
        await check(
            { MinWindowSizeRows(model: $0) },
            differ: { $0.setMinSize(480, axis: .width, for: .grid) },
            agree: {
                $0.setMinSize(
                    $0.minSize(.bsp, .width),
                    axis: .width,
                    for: .grid
                )
            }
        )
    }
}
