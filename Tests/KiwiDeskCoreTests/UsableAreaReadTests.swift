import AppKit
import Testing

@testable import KiwiDeskCore

/// One pass reads each screen's usable area once, and nothing it read
/// outlives the pass: AppKit's own answer can go stale (#1386).
@Suite(
    "Usable area reads per pass",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct UsableAreaReadTests {
    @MainActor
    private final class Reads {
        var counts: [DisplayID: Int] = [:]
        var inset: CGFloat = 0
        var most: Int { counts.values.max() ?? 0 }
    }

    /// Counts AppKit's reads for `body`, each shrunk by `inset`.
    private func counting(_ body: (Reads) throws -> Void) rethrows {
        let saved = GeometryUtils.appKitVisibleFrameOverride
        defer { GeometryUtils.appKitVisibleFrameOverride = saved }
        let reads = Reads()
        GeometryUtils.appKitVisibleFrameOverride = { screen in
            if let id = screen.kiwiDisplayID {
                reads.counts[id, default: 0] += 1
            }
            return screen.frame.insetBy(dx: reads.inset, dy: reads.inset)
        }
        try body(reads)
    }

    @Test("a pass over many windows reads each screen once")
    func onePassOneRead() {
        let core = makeTestCore()
        core.tiler.animation.isEnabled = false
        for id in 1...6 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(id)),
                        pid: 1,
                        appName: "A"
                    )
                )
            )
            core.state.workspaces.add(
                WindowID(UInt32(id)),
                to: SpaceID(id % 2 + 1)
            )
        }
        counting { reads in
            core.retile(pass: .apply)
            #expect(reads.most == 1)
            core.retile(pass: .apply)
            #expect(reads.most == 2)
        }
    }

    @Test("outside a pass every read is live")
    func outsideIsLive() throws {
        let screen = try #require(NSScreen.screens.first)
        makeTestCore().retile()
        counting { reads in
            let before = GeometryUtils.visibleFrame(of: screen)
            reads.inset = 90
            #expect(GeometryUtils.visibleFrame(of: screen) != before)
            #expect(reads.most == 2)
        }
    }

    @Test("nested keeps end with the outer one")
    func nests() throws {
        let screen = try #require(NSScreen.screens.first)
        _ = makeTestCore()
        counting { reads in
            let outer = GeometryUtils.keepUsableAreas()
            let inner = GeometryUtils.keepUsableAreas()
            _ = GeometryUtils.visibleFrame(of: screen)
            inner()
            _ = GeometryUtils.visibleFrame(of: screen)
            #expect(reads.most == 1)
            outer()
            _ = GeometryUtils.visibleFrame(of: screen)
            #expect(reads.most == 2)
        }
    }

    @Test("a menu bar read again drops what the pass kept")
    func menuBarReadDrops() throws {
        let screen = try #require(NSScreen.screens.first)
        _ = makeTestCore()
        let bottoms = DrawnMenuBars.bottoms
        defer { DrawnMenuBars.bottoms = bottoms }
        counting { reads in
            let close = GeometryUtils.keepUsableAreas()
            defer { close() }
            _ = GeometryUtils.visibleFrame(of: screen)
            DrawnMenuBars.refresh(bars: [])
            _ = GeometryUtils.visibleFrame(of: screen)
            #expect(reads.most == 2)
        }
    }
}
