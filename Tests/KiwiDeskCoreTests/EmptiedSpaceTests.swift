import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Closing the last window of a Space keeps the user there (#3932):
/// the report macOS follows it with for a hidden window is dropped
/// and the desktop takes the key once. A press since, a window still
/// shown elsewhere and one made since are honored.
@Suite("A close that empties the Space (#3932)", .serialized)
@MainActor
struct EmptiedSpaceTests {
    static let hidden = DesktopYieldEchoTests.finderWindow
    static let tile = DesktopYieldEchoTests.tile
    static let closer = DesktopYieldEchoTests.app

    /// Who owns the window on Space 3 that macOS falls back to.
    enum Fallback: CaseIterable {
        case finder, otherApp, sameApp

        @MainActor var pid: pid_t {
            switch self {
            case .finder: DesktopYieldEchoTests.finder
            case .otherApp: 900_003
            case .sameApp: EmptiedSpaceTests.closer
            }
        }
    }

    /// Space 1 in front with the focused tile alone, Space 3 holding
    /// the fallback: shown in the second area where `split`.
    func makeCore(
        _ fallback: Fallback = .finder,
        split: Bool = false
    ) throws -> (KiwiCore, DesktopYieldEchoTests.Box) {
        let (core, box) = try DesktopYieldEchoTests().makeCore(split: split)
        add(Self.hidden, pid: fallback.pid, to: 3, in: core)
        core.state.workspaces.focus(Self.hidden, in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.eventLoop.processIdentity.runs = { _ in true }
        return (core, box)
    }

    func add(
        _ id: WindowID,
        pid: pid_t,
        to space: Int,
        in core: KiwiCore
    ) {
        core.state.windows.upsert(
            ManagedWindow(
                id: id,
                pid: pid,
                appName: "App\(pid)",
                frame: CGRect(x: 100, y: 100, width: 400, height: 300)
            )
        )
        core.state.workspaces.add(id, to: SpaceID(space))
    }

    func close(_ id: WindowID = tile, in core: KiwiCore) {
        core.handle(.windowDestroyed(id, wasMinimized: false))
    }

    func report(
        _ id: WindowID = hidden,
        in core: KiwiCore,
        _ box: DesktopYieldEchoTests.Box
    ) {
        box.focusChanges = 0
        core.handle(.windowFocused(id))
    }

    /// A key the tap stamped `ago` seconds before now.
    func pressKey(
        _ core: KiwiCore,
        _ box: DesktopYieldEchoTests.Box
    ) {
        let at = box.now
        core.pressedActivation.lastKeyPress = {
            .init(
                at: at.timeIntervalSinceReferenceDate,
                age: box.now.timeIntervalSince(at)
            )
        }
    }

    func expectStayed(
        _ core: KiwiCore,
        _ box: DesktopYieldEchoTests.Box,
        yields: Int = 1,
        _ location: SourceLocation = #_sourceLocation
    ) {
        #expect(
            core.state.workspaces.activeSpace == SpaceID(1),
            sourceLocation: location
        )
        #expect(
            core.state.workspaces.lastFocused == nil,
            sourceLocation: location
        )
        #expect(
            core.deferred.task(for: .focusFollow) == nil,
            sourceLocation: location
        )
        #expect(core.newerKey == nil, sourceLocation: location)
        #expect(box.yields == yields, sourceLocation: location)
    }

    func expectFollowed(
        _ core: KiwiCore,
        _ box: DesktopYieldEchoTests.Box,
        _ id: WindowID = hidden,
        _ location: SourceLocation = #_sourceLocation
    ) {
        #expect(
            core.state.workspaces.lastFocused == id,
            sourceLocation: location
        )
        #expect(
            core.deferred.task(for: .focusFollow) != nil,
            sourceLocation: location
        )
        #expect(box.yields == 0, sourceLocation: location)
    }

    @Test(
        "A report behind the close is dropped, the desktop takes the key",
        arguments: Fallback.allCases,
        [0.2, 1.96]
    )
    func reportIsDropped(_ fallback: Fallback, after: Double) throws {
        let (core, box) = try makeCore(fallback)
        close(in: core)
        box.now += after
        report(in: core, box)
        expectStayed(core, box)
        #expect(box.focusChanges == 0)
    }

    @Test("A repeated report is dropped too and yields once")
    func repeatIsDropped() throws {
        let (core, box) = try makeCore(.otherApp)
        close(in: core)
        box.now += 0.2
        report(in: core, box)
        box.now += 0.15
        report(in: core, box)
        expectStayed(core, box)
    }

    /// The closing app keeps the front until macOS acts (owner).
    @Test("The close alone hands nothing over")
    func closeAloneIsQuiet() throws {
        let (core, box) = try makeCore()
        close(in: core)
        expectStayed(core, box, yields: 0)
    }

    @Test("Minimizing the last window owes the same")
    func minimizeOwesIt() throws {
        let (core, box) = try makeCore()
        core.handle(.windowDestroyed(Self.tile, wasMinimized: true))
        report(in: core, box)
        expectStayed(core, box)
    }

    @Test(
        "A report past the window is the user's",
        arguments: [(2.9, false), (3.1, true)]
    )
    func lateReport(after delay: Double, honored: Bool) throws {
        let (core, box) = try makeCore()
        close(in: core)
        box.now += delay
        report(in: core, box)
        if honored {
            expectFollowed(core, box)
        } else {
            expectStayed(core, box)
        }
    }

    /// The owner, 2026-12-16: a window still shown keeps the key.
    @Test("A window shown in another area keeps the key")
    func shownWindowKeepsTheKey() throws {
        let (core, box) = try makeCore(.otherApp, split: true)
        close(in: core)
        box.now += 0.1
        report(in: core, box)
        expectFollowed(core, box)
    }

    @Test("A window made since the close is honored")
    func newWindowIsHonored() throws {
        let (core, box) = try makeCore()
        close(in: core)
        add(WindowID(8), pid: 900_004, to: 4, in: core)
        report(WindowID(8), in: core, box)
        expectFollowed(core, box, WindowID(8))
    }

    // MARK: the user's own acts

    @Test("A key press since the close is the user's switch")
    func pressIsHonored() throws {
        let (core, box) = try makeCore()
        close(in: core)
        box.now += 0.1
        pressKey(core, box)
        box.now += 0.1
        report(in: core, box)
        expectFollowed(core, box)
    }

    /// ⌘Tab held past `pick`'s two seconds and its key grace.
    @Test("A press the activation pick has outlived still counts")
    func longHeldPressIsHonored() throws {
        let (core, box) = try makeCore()
        close(in: core)
        box.now += 0.1
        pressKey(core, box)
        box.now += 2.5
        report(in: core, box)
        expectFollowed(core, box)
    }

    /// A Dock click reaches no window of KiwiDesk's.
    @Test("A click since the close is the user's switch")
    func clickIsHonored() throws {
        let (core, box) = try makeCore()
        close(in: core)
        box.now += 0.1
        core.stampLeftClick(at: CGPoint(x: 700, y: 1430))
        box.now += 0.1
        report(in: core, box)
        expectFollowed(core, box)
    }

    /// The control: macOS activates the fallback behind the ⌘W, and
    /// the press binds to it, which must prove nothing.
    @Test("The closing press bound to the fallback does not count")
    func closingPressDoesNotCount() throws {
        let (core, box) = try makeCore()
        pressKey(core, box)
        core.stampLeftClick(at: CGPoint(x: 700, y: 1430))
        box.now += 0.05
        close(in: core)
        box.now += 0.05
        core.noteAppActivation(
            AppActivation(
                pid: Fallback.finder.pid,
                bundleID: nil,
                launchedAt: nil
            )
        )
        try #require(
            core.pressedActivation.pick(now: box.now)?.pid
                == Fallback.finder.pid
        )
        report(in: core, box)
        expectStayed(core, box)
    }

    @Test("A Space KiwiDesk switched to since ends the record")
    func switchEndsIt() throws {
        let (core, box) = try makeCore(.otherApp)
        close(in: core)
        core.execute("focus_space", args: [.string("2")])
        box.yields = 0
        report(in: core, box)
        expectFollowed(core, box)
    }

    @Test("A focus KiwiDesk gave the window since is honored")
    func ownRaiseIsHonored() throws {
        let (core, box) = try makeCore()
        close(in: core)
        box.now += 0.1
        core.stampSelfRaise(Self.hidden, now: box.now)
        report(in: core, box)
        #expect(core.state.workspaces.lastFocused == Self.hidden)
        #expect(box.yields == 0)
    }

    // MARK: removals that arm nothing

    @Test("A Space with a window left raises it and arms nothing")
    func windowLeftArmsNothing() throws {
        let (core, box) = try makeCore()
        add(WindowID(9), pid: 900_005, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        close(in: core)
        #expect(core.desktopYield.emptied == nil)
        #expect(box.yields == 0)
    }

    @Test("⌘H arms nothing, its stand-down's macOS pick stands")
    func hideArmsNothing() throws {
        let (core, box) = try makeCore()
        core.handle(.windowHidden(Self.tile))
        #expect(core.desktopYield.emptied == nil)
        report(in: core, box)
        expectFollowed(core, box)
    }

    @Test("A close on another Space arms nothing")
    func otherSpaceArmsNothing() throws {
        let (core, _) = try makeCore()
        close(Self.hidden, in: core)
        #expect(core.desktopYield.emptied == nil)
    }

    // MARK: the key gate

    /// A shut gate would leave a ⌘Tab unstamped, so dropped.
    @Test("The record holds the key stamp gate open to its end")
    func gateStaysOpen() throws {
        let (core, box) = try makeCore()
        var pending: [(TimeInterval, @MainActor () -> Void)] = []
        core.keyStampGate.schedule = { pending.append(($0, $1)) }
        core.tiler.placements.forgetAll()
        core.keyStampGate.armed = false
        core.keys.setKeyStampGate(open: false)
        core.raiseHandBack.anchorFocus = nil
        core.noteEmptiedSpace(closing: nil)
        #expect(!core.keys.keyPressStamp.gateOpen)  // the tile has it
        core.state.apply(.windowDestroyed(Self.tile, wasMinimized: false))
        core.noteEmptiedSpace(closing: Self.closer)
        #expect(core.keys.keyPressStamp.gateOpen)
        var left = EmptiedSpaceTests.window
        while !pending.isEmpty, left > 0 {
            let (delay, body) = pending.removeFirst()
            left -= delay
            box.now += delay
            body()
            #expect(core.keys.keyPressStamp.gateOpen == (left > 1e-6))
        }
        #expect(pending.isEmpty)
    }

    static let window = KiwiCore.emptiedSpaceWindow
}
