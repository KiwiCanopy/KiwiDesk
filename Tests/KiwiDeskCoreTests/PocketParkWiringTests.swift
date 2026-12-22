import AppKit
import Testing

@testable import KiwiDeskCore

/// The stash pass parks a pocketed window on the screen it is on
/// (#4233). The screens are fabricated clear of the host's, so the
/// fallback and a pick from `ScreenList` both answer elsewhere.
@Suite("Pocket park wiring (#4233)", .serialized)
@MainActor
struct PocketParkWiringTests {
    private let id = WindowID(1)

    @Test("the stash pass parks it on its own screen")
    func parksOnItsOwnScreen() throws {
        let core = makeTestCore()
        let screens = [20_000, 21_000].map {
            CGRect(x: $0, y: 0, width: 1000, height: 800)
        }
        core.tiler.allScreenBounds = { screens }
        let frame = CGRect(x: 21_100, y: 100, width: 600, height: 400)
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: id,
                    pid: 900_001,
                    appName: "App",
                    frame: frame
                )
            )
        )
        core.state.markPocketWindow(id)
        core.state.pocketWindow(id)
        #expect(core.state.pocketedWindows == [id])
        try #require(!core.state.workspaces.visibleSpaces.isEmpty)
        core.tiler.stashInactive(
            state: core.state,
            fallback: try #require(NSScreen.screens.first),
            forcesDepartures: false
        )
        let parked = TilingEngine.stashFrame(
            frame,
            in: screens[1],
            corner: TilingEngine.optimalHideCorner(
                for: screens[1],
                among: screens
            )
        )
        #expect(core.tiler.commandedFrame(of: id) == parked)
    }
}
