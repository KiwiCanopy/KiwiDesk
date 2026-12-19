import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// An app hidden with ⌘H and then quit leaves nothing behind
/// (#3988): its windows' departures end at the exit, through the
/// real event handler, as an away window's do. A hidden window is
/// in neither `windows` nor `awayWindows`, so the exit reaches it
/// only through the pid its hide recorded.
@Suite("Hide then quit forgets the windows (#3988)", .serialized)
@MainActor
struct HiddenThenQuitTests {
    private let one = SpaceID("1")
    private let seven = SpaceID("7")
    private let quitter: pid_t = 900_001
    private let other: pid_t = 900_002

    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-hide-quit-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.state.workspaces.ensureSpace(one)
        return core
    }

    private func window(_ id: UInt32, pid: pid_t) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: pid, appName: "App\(pid)")
    }

    /// Window 20 of `quitter`, alone in Space 7, hidden with ⌘H.
    private func hiddenInSeven() -> KiwiCore {
        let core = makeCore()
        core.state.workspaces.ensureSpace(seven)
        core.handle(.windowCreated(window(20, pid: quitter)))
        core.state.workspaces.add(WindowID(20), to: seven)
        core.handle(.windowHidden(WindowID(20)))
        #expect(core.state.rememberedSpaces[WindowID(20)] == .departed(seven))
        #expect(core.state.hiddenDepartures[WindowID(20)] == quitter)
        #expect(core.state.departedSlots[WindowID(20)] != nil)
        #expect(!core.spaceHoldsNothing(seven))
        return core
    }

    @Test("the hidden app's exit ends its window's departure")
    func quitEndsTheHiddenDeparture() {
        let core = hiddenInSeven()
        core.handle(.appTerminated(pid: quitter))
        #expect(core.state.rememberedSpaces[WindowID(20)] == nil)
        #expect(core.state.departedSlots[WindowID(20)] == nil)
        #expect(core.state.hiddenDepartures.isEmpty)
        #expect(core.spaceHoldsNothing(seven))
    }

    @Test("another app's exit keeps the hidden window's departure")
    func otherExitKeepsTheDeparture() {
        let core = hiddenInSeven()
        core.handle(.appTerminated(pid: other))
        #expect(core.state.rememberedSpaces[WindowID(20)] == .departed(seven))
        #expect(core.state.hiddenDepartures[WindowID(20)] == quitter)
        #expect(!core.spaceHoldsNothing(seven))
    }

    /// The held-Space desk's temporary Space 9 with window 13 (pid
    /// 1) hidden in it, not shown: the exit deletes it through the
    /// real handler's retile.
    @Test("the hidden app's exit deletes its temporary Space")
    func quitDeletesTheTemporarySpace() throws {
        let desk = HeldSpaceDesk()
        let scratch = SpaceID(9)
        let core = try desk.docked()
        core.execute(
            "move_to_space",
            args: [.string(scratch.raw), .number(13)]
        )
        core.execute(
            "pin_space_to_display",
            args: [.string(scratch.raw), .string(desk.builtIn.fingerprint)]
        )
        core.retile()
        core.state.workspaces.activate(SpaceID(1))
        core.handle(.windowHidden(WindowID(13)))
        #expect(core.isTemporary(scratch))
        #expect(core.state.workspaces[scratch] != nil, "hidden: kept")
        core.handle(.appTerminated(pid: 1))
        #expect(core.state.workspaces[scratch] == nil)
    }

    @Test("the hidden app's exit ends its window's BSP split")
    func quitEndsTheHiddenSplit() {
        let core = makeCore()
        core.handle(.windowCreated(window(1, pid: quitter)))
        core.handle(.windowCreated(window(2, pid: other)))
        let splits = { core.sessionRatios(of: self.one).bspSplits }
        core.state.apply(.windowFocused(WindowID(1)))
        core.execute("resize", args: [.string("x"), .number(200)])
        #expect(splits()?.ratio(of: WindowID(1), sideBySide: true) != nil)
        core.handle(.windowHidden(WindowID(1)))
        // A hide comes back under the same id and keeps its split.
        #expect(splits()?.ratio(of: WindowID(1), sideBySide: true) != nil)
        core.handle(.appTerminated(pid: quitter))
        #expect(splits()?.ratio(of: WindowID(1), sideBySide: true) == nil)
    }
}
