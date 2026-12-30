import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// A Space's own layout values and the dragged sizes a revert drops
/// (#4469): a value the Space never had hides nothing, so giving up
/// its other values leaves the dragged size.
@Suite("Dragged sizes and a Space's own values (#4469)", .serialized)
@MainActor
struct RevertShadowOverrideTests {
    private let space = SpaceID("1")

    /// The entries that see a move between Space 1's own values.
    private func moved(
        _ write: (inout TilingSettings) -> Void
    ) -> [(SessionRatios) -> SessionRatios] {
        let old = TilingSettings()
        var new = old
        write(&new)
        // Both ways: an own value given, and one given up.
        let forth = KiwiCore.sizingShadows.filter {
            $0.movedIn(old, new) == [space]
        }
        let back = KiwiCore.sizingShadows.filter {
            $0.movedIn(new, old) == [space]
        }
        #expect(forth.count == back.count)
        return back.map { shadow in
            { ratios in
                var ratios = ratios
                shadow.clear(&ratios)
                return ratios
            }
        }
    }

    @Test("a value that is no size moves no dragged size")
    func otherValues() {
        let writes: [String: (inout TilingSettings) -> Void] = [
            "bsp": {
                var own = BspOverride()
                own.strategy = .longestSide
                $0.bsp.override["1"] = own
            },
            "stack": {
                var own = StackOverride()
                own.masterCount = 2
                $0.stack.override["1"] = own
            },
            "scrolling": {
                var own = ScrollingOverride()
                own.anchor = .center
                $0.scrolling.override["1"] = own
            },
            "grid": {
                var own = GridOverride()
                own.columns = 5
                $0.grid.override["1"] = own
            },
        ]
        for (layout, write) in writes {
            #expect(moved(write).isEmpty, "\(layout)")
        }
    }

    @Test("an own size moves the dragged size it hides")
    func ownSizes() {
        var full = SessionRatios()
        full.splitRatioH = 0.1
        full.splitRatioV = 0.1
        full.masterRatio = 0.1
        full.slotSize = .auto
        full.gridColumnWeights = [1]
        full.gridRowWeights = [1]
        let cases:
            [(
                String, (inout TilingSettings) -> Void,
                (inout SessionRatios) -> Void
            )] = [
                (
                    "ratio_h",
                    {
                        var own = BspOverride()
                        own.splitRatioH = 0.7
                        $0.bsp.override["1"] = own
                    }, { $0.splitRatioH = nil }
                ),
                (
                    "ratio_v",
                    {
                        var own = BspOverride()
                        own.splitRatioV = 0.7
                        $0.bsp.override["1"] = own
                    }, { $0.splitRatioV = nil }
                ),
                (
                    "master_ratio",
                    {
                        var own = StackOverride()
                        own.masterRatio = 0.7
                        $0.stack.override["1"] = own
                    }, { $0.masterRatio = nil }
                ),
                (
                    "slot_size",
                    {
                        var own = ScrollingOverride()
                        own.slotSize = .points(321)
                        $0.scrolling.override["1"] = own
                    }, { $0.slotSize = nil }
                ),
                (
                    "column_weights",
                    {
                        var own = GridOverride()
                        own.columnWeights = [2, 1]
                        $0.grid.override["1"] = own
                    }, { $0.gridColumnWeights = nil }
                ),
                (
                    "row_weights",
                    {
                        var own = GridOverride()
                        own.rowWeights = [2, 1]
                        $0.grid.override["1"] = own
                    }, { $0.gridRowWeights = nil }
                ),
            ]
        for (name, write, clear) in cases {
            let shadows = moved(write)
            #expect(shadows.count == 1, "\(name)")
            var expected = full
            clear(&expected)
            #expect(shadows.first?(full) == expected, "\(name)")
        }
    }

    @Test("reverting a Space's master count keeps its dragged ratio")
    func revertKeepsTheRatio() throws {
        let core = try KeepFixture.core()
        try core.profiles.save(KeepFixture.profile("Odd"))
        KeepFixture.load("Odd", core)
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        core.state.workspaces.activate(space)
        core.setSpaceMode(space, .stack, keepingSizes: false)
        for id: UInt32 in 1...3 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
                )
            )
        }
        try #require(core.state.workspaces[space]?.windows.count == 3)
        let set = core.execute(
            "stack.set_master_count_override",
            args: [.string("1"), .number(2)]
        )
        try #require(set.isSuccess)
        core.writeMasterRatio(0.7, for: space)
        let ids = try #require(core.unsavedLiveSettings()).leaves.keys
        try #require(!ids.isEmpty)
        let outcome = core.revertUnsavedLive(Array(ids))
        // Stored nowhere, so putting it back takes it away (#4481).
        #expect(outcome.refused.isEmpty)
        #expect(outcome.reverted.count == ids.count)
        #expect(core.tiler.settings.stack.override[space] == nil)
        #expect(core.sessionRatios(of: space).masterRatio == 0.7)
    }
}
