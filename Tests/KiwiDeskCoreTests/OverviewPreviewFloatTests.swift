import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// A float that comes from another screen (#4528): the drop moves it
/// to the same place on the target's screen, so the preview has to
/// draw it there. One screen moves no float, and proves nothing.
@Suite("Overview drop preview over two screens (#4528)", .serialized)
@MainActor
struct OverviewPreviewFloatTests {
    private let one = SpaceID("1")
    private let two = SpaceID("2")
    private let float = WindowID(23)

    @Test("a float from another screen is previewed on the target's")
    func movesAlong() throws {
        let core = makeTestCore()
        // Saved after a test core set its own, which the restore keeps.
        let savedList = ScreenList.override
        let savedFrames = GeometryUtils.appKitVisibleFrameOverride
        defer {
            ScreenList.override = savedList
            GeometryUtils.appKitVisibleFrameOverride = savedFrames
        }
        let left = FakeScreen(900_001, x: 0)
        let right = FakeScreen(900_002, x: 1000)
        ScreenList.override = { [left, right] }
        GeometryUtils.appKitVisibleFrameOverride = { $0.frame }
        core.tiler.visibleBounds = { GeometryUtils.axVisibleFrame(of: $0) }
        core.tiler.animation.isEnabled = false
        core.tiler.settings = core.tiler.settings.hidingEveryBar()
        for space in [one, two] {
            core.execute("create_space", args: [.string(space.raw)])
        }
        core.state.workspaces.assign(one, to: DisplayID(900_001))
        core.state.workspaces.assign(two, to: DisplayID(900_002))
        let home = GeometryUtils.axVisibleFrame(of: right)
            .insetBy(dx: 300, dy: 200)
        core.state.windows.upsert(
            ManagedWindow(
                id: float,
                pid: 900_723,
                appName: "App",
                frame: home,
                isFloating: true
            )
        )
        core.state.workspaces.add(float, to: two)

        let preview = core.overviewPreview(of: [float], at: nil, in: one)
        let drawn = try #require(
            preview?.windows.first { $0.id == float }
        )
        #expect(drawn.floating)
        #expect(drawn.place == .shown(home.offsetBy(dx: -1000, dy: 0)))
        // A picture moves nothing.
        #expect(core.state.windows[float]?.frame == home)
        #expect(core.state.workspaces.space(of: float) == two)
    }
}

/// A screen AppKit never drew: its number and a frame of its own,
/// since AppKit traps on an undrawn screen's frame.
private final class FakeScreen: NSScreen {
    private let number: UInt32
    private let rect: CGRect

    init(_ number: UInt32, x: CGFloat) {
        self.number = number
        rect = CGRect(x: x, y: 0, width: 1000, height: 800)
        super.init()
    }

    override var frame: NSRect { rect }
    override var visibleFrame: NSRect { rect }

    override var deviceDescription: [NSDeviceDescriptionKey: Any] {
        [NSDeviceDescriptionKey("NSScreenNumber"): NSNumber(value: number)]
    }
}
