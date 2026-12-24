import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The pocket is per Desktop (#4233): a pocket window left on
/// another Desktop keeps its slot, and `pocket` and `pocket_app`
/// step over it. `leave` is what a Desktop switch does to a window:
/// its app stops listing it, and the away ledger takes it.
@Suite("Pocket windows on another Desktop (#4233)", .serialized)
@MainActor
struct PocketAwayTests {
    private let one = WindowID(1)
    private let two = WindowID(2)
    private let three = WindowID(3)

    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-pocket-away-\(UUID().uuidString)"
                )
        )
        for id in [three, two, one] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: id,
                        pid: 900_000 + pid_t(id.raw),
                        appName: "App\(id.raw)",
                        frame: CGRect(x: 100, y: 100, width: 600, height: 400)
                    )
                )
            )
        }
        core.eventLoop.processIdentity.runs = { _ in true }
        return core
    }

    private func mark(_ core: KiwiCore, _ ids: [WindowID]) {
        for id in ids {
            core.handle(.windowFocused(id))
            core.state.markPocketWindow(id)
        }
        core.state.apply(.windowFocused(three))
    }

    private func leave(_ core: KiwiCore, _ id: WindowID) {
        let window = core.state.windows[id]
        core.state.apply(.windowDestroyed(id, wasMinimized: false))
        core.state.awayWindows[id] = AwayWindow(
            id: id,
            pid: window?.pid ?? 0,
            appName: window?.appName ?? "",
            appBundleID: window?.appBundleID,
            title: "",
            nativeSpace: 11
        )
    }

    @Test("a slot keeps its phase while its Desktop is hidden")
    func slotSurvives() {
        let core = makeCore()
        mark(core, [one, two])
        core.putInPocket(one)
        leave(core, one)
        leave(core, two)
        #expect(core.state.pocketPhase(of: one) == .pocketed)
        #expect(core.state.pocketPhase(of: two) == .out)
        #expect(core.awayPocketWindows() == [one, two])
    }

    @Test("an away out window is not put back; the one here is")
    func awayOutIsSkipped() {
        let core = makeCore()
        mark(core, [one, two])
        leave(core, two)
        #expect(core.execute("pocket").isSuccess)
        #expect(core.state.pocketPhase(of: one) == .pocketed)
        #expect(core.state.pocketPhase(of: two) == .out)
    }

    /// A slow app still lists its window after the switch away, so
    /// the slot's own tracking says nothing.
    @Test("an out window still tracked elsewhere is not put back")
    func trackedAwayOutIsSkipped() {
        let core = makeCore()
        mark(core, [one, two])
        #expect(
            core.state.pocketPutBackNext(focused: nil, skipping: [])
                == two
        )
        core.windowIsOnShownDesktop = { [two] in $0 != two }
        #expect(core.execute("pocket").isSuccess)
        #expect(core.state.pocketPhase(of: one) == .pocketed)
        #expect(core.state.pocketPhase(of: two) == .out)
    }

    @Test("a press that empties a slot spares the focus beside an away one")
    func emptiedPressBesideAnAwayOne() {
        let core = makeCore()
        mark(core, [one, two])
        core.putInPocket(one)
        core.putInPocket(two)
        leave(core, two)
        core.state.apply(.windowDestroyed(one, wasMinimized: false))
        core.eventLoop.processIdentity.runs = { $0 != 900_001 }
        core.state.apply(.windowFocused(three))
        #expect(core.execute("pocket").isSuccess)
        #expect(core.state.pocket.map(\.window) == [two])
    }

    /// With none here the press acts on the focus, so it needs the
    /// focused window's app in front (#292).
    @Test("only away windows leave the press to the focus preflight")
    func onlyAwayAsksThePreflight() {
        let core = makeCore()
        mark(core, [one])
        core.putInPocket(one)
        core.state.apply(.windowFocused(three))
        core.frontmostPIDProvider = { 1 }
        leave(core, one)
        #expect(!core.execute("pocket").isSuccess)
        #expect(core.state.pocket.map(\.window) == [one])
    }

    @Test("two of one app's slots on a Desktop: the out one goes first")
    func appSlotPrefersTheOutOne() {
        let core = makeCore()
        core.state.markPocketWindow(one, owner: "app")
        core.state.pocketWindow(one)
        core.state.markPocketWindow(two, owner: "app")
        #expect(core.state.pocket.map(\.window) == [one, two])
        #expect(
            core.state.pocketSlot(ownedBy: "app", skipping: [])?.window
                == two
        )
        #expect(
            core.state.pocketSlot(ownedBy: "app", skipping: [two])?.window
                == one
        )
    }

    @Test("a pocketed window is filed in no Space it left before")
    func pocketedForgetsItsSpace() {
        let core = makeCore()
        core.state.remember(one, in: SpaceID("1"))
        core.state.markPocketWindow(one)
        core.state.pocketWindow(one)
        #expect(core.state.rememberedSpaces[one] == nil)
    }

    /// `two` went in last, so it is the one a press takes out when
    /// both are here.
    @Test("an away window put in last does not block the one here")
    func awayPocketedIsSkipped() {
        let core = makeCore()
        mark(core, [one, two])
        core.putInPocket(one)
        core.putInPocket(two)
        leave(core, two)
        #expect(core.execute("pocket").isSuccess)
        #expect(core.state.pocketPhase(of: one) == .out)
        #expect(core.state.pocketPhase(of: two) == .pocketed)
    }

    @Test("with every pocket window away, the press takes the focus")
    func onlyAwayTakesTheFocus() {
        let core = makeCore()
        mark(core, [one])
        core.putInPocket(one)
        leave(core, one)
        core.state.apply(.windowFocused(three))
        #expect(core.shownGeneralPocket.isEmpty)
        #expect(core.execute("pocket").isSuccess)
        #expect(core.state.pocket.map(\.window).contains(three))
        #expect(core.state.pocketPhase(of: one) == .pocketed)
    }

    @Test("a named take-out of an away window says where it is")
    func takeOutRefuses() {
        let core = makeCore()
        mark(core, [one])
        core.putInPocket(one)
        leave(core, one)
        #expect(!core.canTakePocketOut(one))
        #expect(!core.takePocketOut(one))
        #expect(core.takeOutFailure(one) == KiwiCore.pocketOnAnotherDesktop)
        #expect(core.state.pocketPhase(of: one) == .pocketed)
    }

    /// A hidden app's window is not away: its slot still refuses.
    @Test("a hidden app's slot still holds the key")
    func hiddenAppStillRefuses() {
        let core = makeCore()
        mark(core, [one])
        core.state.apply(.windowHidden(one))
        let response = core.execute("pocket")
        #expect(response.error == KiwiCore.pocketAppHidden)
        #expect(core.state.pocket.map(\.window) == [one])
    }

    @Test("pocket_app opens a window here beside an away one")
    func appKeyOpensHere() {
        let fixture = PocketAppFixture()
        let core = fixture.core
        core.eventLoop.processIdentity.runs = { _ in true }
        fixture.press()
        fixture.arrive(2)
        #expect(fixture.owner(of: two) == PocketAppFixture.app)
        fixture.running = PocketAppFixture.pid
        leave(core, two)
        #expect(fixture.press().isSuccess)
        #expect(fixture.pressed == [PocketAppFixture.pid])
        #expect(fixture.activated.isEmpty)
        fixture.arrive(3)
        #expect(fixture.owner(of: three) == PocketAppFixture.app)
        #expect(fixture.owner(of: two) == PocketAppFixture.app)
        #expect(core.state.pocketPhase(of: two) != nil)
    }

    /// `move_to_desktop_and_follow`'s arrival (#1207): a
    /// pocketed window reached on its own Desktop comes out.
    @Test("a pocketed window a follow focus reaches comes out")
    func followTakesItOut() {
        let core = makeCore()
        mark(core, [one])
        core.putInPocket(one)
        core.followFocus.record(one)
        core.payFollowedFocus(arrived: one)
        #expect(core.state.pocketPhase(of: one) == .out)
    }

    /// Back on its Desktop, not listed yet: the ledger still files
    /// it, and the press must not pocket the focus in its place.
    @Test("the compositor outranks the ledger on the way back")
    func shownDesktopIsHere() {
        let core = makeCore()
        mark(core, [one])
        core.putInPocket(one)
        leave(core, one)
        core.windowIsOnShownDesktop = { _ in true }
        core.state.apply(.windowFocused(three))
        #expect(!core.windowIsAway(one))
        #expect(!core.execute("pocket").isSuccess)
        #expect(core.state.pocket.map(\.window) == [one])
    }

    @Test("a window still tracked after the switch away reads away")
    func trackedElsewhereIsAway() {
        let core = makeCore()
        mark(core, [one])
        core.putInPocket(one)
        core.windowIsOnShownDesktop = { [one] in $0 != one }
        #expect(core.windowIsAway(one))
        #expect(!core.canTakePocketOut(one))
    }
}
