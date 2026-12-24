import Foundation
import Testing

@testable import KiwiDeskCore

// MARK: - Suite

/// `gather` (#1510): every window of an app into the Space the
/// user is on — tracked ones filed in the Space Bar's reading
/// order, a native fullscreen window left in its own Space, one on
/// another Desktop left there (`WindowStaysOnDesktopTests`).
/// Nothing launches: an app with nothing to gather refuses.
@Suite("gather (#1510)", .serialized)
@MainActor
struct GatherTests {
    private let bundle = "app.test.notes"
    private let pid: pid_t = 100

    private func makeCore() -> KiwiCore {
        let core = makeTestCore()
        for space in ["1", "2", "3"] {
            core.state.workspaces.ensureSpace(SpaceID(space))
        }
        core.state.workspaces.activate("1")
        return core
    }

    private func window(
        _ core: KiwiCore,
        _ id: UInt32,
        in space: String,
        bundleID: String? = nil,
        fullscreen: Bool = false
    ) {
        var window = ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Notes",
            appBundleID: bundleID ?? bundle
        )
        window.isFullscreen = fullscreen
        core.state.apply(.windowCreated(window))
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
    }

    @Test("the app's windows come into the active Space, in order")
    func gathersTracked() {
        let core = makeCore()
        window(core, 1, in: "1", bundleID: "app.test.other")
        window(core, 3, in: "3")
        window(core, 2, in: "2")
        window(core, 4, in: "2")
        window(core, 5, in: "3", bundleID: "app.test.other")
        let response = core.execute("gather", args: [.string(bundle)])
        #expect(response.isSuccess)
        let active = core.state.workspaces[SpaceID("1")]?.windows
        #expect(
            active == [WindowID(1), WindowID(2), WindowID(4), WindowID(3)]
        )
        #expect(core.state.workspaces.space(of: WindowID(5)) == "3")
    }

    @Test("a native fullscreen window keeps its own Space")
    func fullscreenStays() {
        let core = makeCore()
        window(core, 2, in: "2")
        window(core, 3, in: "3", fullscreen: true)
        #expect(core.execute("gather", args: [.string(bundle)]).isSuccess)
        #expect(core.state.workspaces.space(of: WindowID(2)) == "1")
        #expect(core.state.workspaces.space(of: WindowID(3)) == "3")
    }

    @Test("nothing to gather refuses and launches nothing")
    func nothingRefuses() {
        let core = makeCore()
        window(core, 1, in: "1")
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        let response = core.execute("gather", args: [.string(bundle)])
        #expect(!response.isSuccess)
        let cue = WindowActionRefusal.nothingToGather(app: "").logReason
        #expect(logs.contains { $0.contains(cue) })
    }

    @Test("the first gathered window takes the focus")
    func firstTakesFocus() {
        let core = makeCore()
        window(core, 1, in: "1", bundleID: "app.test.other")
        core.state.workspaces.focus(WindowID(1), in: "1")
        window(core, 2, in: "2")
        window(core, 3, in: "3")
        #expect(core.execute("gather", args: [.string(bundle)]).isSuccess)
        #expect(core.state.workspaces.lastFocused == WindowID(2))
    }
}
