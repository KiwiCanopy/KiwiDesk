import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A press a KiwiDesk bar absorbed binds no activation (#3905):
/// the bar's own command takes the focus, so an app coming forward
/// after it is no pick and its report inside a pan's echo window
/// is still the #1161 bounce. Driven through `stampLeftClick`, so
/// the call site's `barAbsorbs` read is what is held; the record
/// alone is `PressedActivationTests`'. Needs a screen to paint the
/// Space Bar on.
@Suite("A bar press binds no activation (#3905)", .serialized)
@MainActor
struct PressedActivationBarTests {
    private static let target = WindowID(1)
    private static let other = WindowID(2)
    private static let targetPid: pid_t = 900_001

    private func makeBarredCore(on screen: NSScreen) -> KiwiCore? {
        guard let display = screen.kiwiDisplay else { return nil }
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in screen.frame }
        core.tiler.allScreenBounds = { [screen.frame] }
        core.state.apply(.displaysChanged([display]))
        for id in 1...2 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(id)),
                        pid: pid_t(900_000 + id),
                        appName: "App\(id)",
                        frame: CGRect(
                            x: screen.frame.minX + 500 * CGFloat(id - 1),
                            y: screen.frame.minY + 200,
                            width: 400,
                            height: 300
                        )
                    )
                )
            )
        }
        core.resolveSpaceDisplays(mainID: display.id)
        core.execute(
            "set_mode",
            args: [.string("1"), .string("scrolling")]
        )
        core.tiler.settings.spaceBarStyle.visibility = .always
        core.tiler.settings.barEdge = .top
        core.tiler.settings.kiwishelf.thickness = 40
        NativeSpaces.currentSpaceIsUserOverride = { _ in true }
        core.updateBars()
        let space = core.state.workspaces.space(of: Self.target)!
        core.tiler.placements.forgetAll()
        core.tiler.placements.stamp(
            Self.target,
            target: CGRect(x: 800, y: 100, width: 400, height: 300)
        )
        core.state.workspaces.focus(Self.other, in: space)
        core.wallClock = { Date(timeIntervalSince1970: 1_000) }
        return core
    }

    private func pressAndReport(
        _ core: KiwiCore,
        at point: CGPoint
    ) {
        core.stampLeftClick(at: point)
        core.noteAppActivation(
            AppActivation(
                pid: Self.targetPid,
                bundleID: nil,
                launchedAt: nil
            )
        )
        core.handle(.windowFocused(Self.target))
    }

    @Test(
        "An activation after a bar press is still a bounce",
        .enabled(if: NSScreen.main != nil)
    )
    func barPressBindsNothing() throws {
        let screen = try #require(NSScreen.screens.first)
        let core = try #require(makeBarredCore(on: screen))
        defer { NativeSpaces.currentSpaceIsUserOverride = nil }
        let strip = try #require(
            core.spaceBars.shownStrips.first?.strip,
            "no bar painted — the clause would pass vacuously"
        )
        pressAndReport(core, at: CGPoint(x: strip.midX, y: strip.midY))
        #expect(core.activeSpace?.focused == Self.other)
    }

    /// The control: the same press beside the bar binds.
    @Test(
        "An activation after a press beside the bar is honored",
        .enabled(if: NSScreen.main != nil)
    )
    func pressBesideTheBarBinds() throws {
        let screen = try #require(NSScreen.screens.first)
        let core = try #require(makeBarredCore(on: screen))
        defer { NativeSpaces.currentSpaceIsUserOverride = nil }
        let strip = try #require(
            core.spaceBars.shownStrips.first?.strip,
            "no bar painted — the control would mean nothing"
        )
        let beside = CGPoint(x: strip.midX, y: strip.maxY + 400)
        #expect(core.clickReachedWindow(at: beside) == nil)
        pressAndReport(core, at: beside)
        #expect(core.activeSpace?.focused == Self.target)
    }
}
