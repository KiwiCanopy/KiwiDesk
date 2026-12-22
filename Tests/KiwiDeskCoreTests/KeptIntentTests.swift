import Foundation
import Testing

@testable import KiwiDeskCore

/// A window that leaves without closing keeps its hand float, sticky
/// scope and reach pin by its id, whatever its title does (#3846);
/// the app-and-title memory is for windows that ended (#160, #414).
/// Driven through `KiwiCore.handle`, where the gone verdict sits.
/// Process-global overrides, so serialized.
@Suite("Intents kept by window id (#3846)", .serialized)
@MainActor
struct KeptIntentTests {
    static let pid: pid_t = 900_846
    let id = WindowID(1)

    /// How a window leaves without closing.
    enum Leave: CaseIterable, Sendable {
        case desktopSwitch, hide, minimize
    }

    func makeCore() -> KiwiCore {
        let core = makeAuthorityCore()
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(1, display: "UUID-A", current: true),
            authoritySpace(4, display: "UUID-A"),
        ]
        core.desktopMemory.readWindowSpace = { _ in .hosted(4) }
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        return core
    }

    func arrive(
        _ core: KiwiCore,
        _ id: WindowID? = nil,
        title: String = "Doc",
        pid: pid_t = pid,
        _ verdict: FloatVerdict = .tiles
    ) {
        let id = id ?? self.id
        var window = ManagedWindow(
            id: id,
            pid: pid,
            appName: "App",
            title: title
        )
        window.isFloating = verdict.floats
        core.eventLoop.detectedFloating[id] = verdict
        core.handle(.windowCreated(window))
    }

    func leave(
        _ core: KiwiCore,
        _ how: Leave,
        _ id: WindowID? = nil
    ) {
        let id = id ?? self.id
        switch how {
        case .desktopSwitch:
            core.handle(.windowDestroyed(id, wasMinimized: false))
        case .hide: core.handle(.windowHidden(id))
        case .minimize:
            core.handle(.windowDestroyed(id, wasMinimized: true))
        }
    }

    /// A close the compositor confirms: the window is hosted nowhere.
    func close(_ core: KiwiCore, _ id: WindowID) {
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(id, wasMinimized: false))
        core.desktopMemory.readWindowSpace = { _ in .hosted(4) }
    }

    func floats(_ core: KiwiCore, _ id: WindowID? = nil) -> Bool? {
        core.state.windows[id ?? self.id]?.isFloating
    }

    func sticky(
        _ core: KiwiCore,
        _ id: WindowID? = nil
    ) -> StickyScope? {
        core.state.windows[id ?? self.id]?.stickyScope
    }

    @Test(
        "a changed title keeps all three",
        arguments: Leave.allCases
    )
    func changedTitleKeeps(how: Leave) {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        arrive(core)
        core.state.setFloating(id, true)
        core.state.setSticky(id, .display)
        core.state.stickyReachOverrides[id] = false
        leave(core, how)
        #expect(core.state.windows[id] == nil)
        #expect(core.state.stickyReachOverrides[id] == nil)
        #expect(core.state.rememberedFloating.isEmpty)
        #expect(core.state.rememberedSticky.isEmpty)
        arrive(core, title: "Other")
        #expect(floats(core) == true)
        #expect(core.state.userFloated == [id])
        #expect(sticky(core) == .display)
        #expect(core.state.stickyReachOverrides[id] == false)
    }

    /// A second trip parks what the window has then, not what the
    /// first one did.
    @Test("each trip parks the state of its own departure")
    func everyTripParksAnew() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        arrive(core)
        core.state.setFloating(id, true)
        core.state.setSticky(id, .global)
        leave(core, .desktopSwitch)
        arrive(core, title: "B")
        core.state.setFloating(id, false)
        core.state.setSticky(id, .none)
        leave(core, .desktopSwitch)
        arrive(core, title: "C")
        #expect(floats(core) == false)
        #expect(sticky(core) == StickyScope.none)
    }

    /// The title memory belongs to the closed namesake's reopen: the
    /// returning window takes nothing from it, at its arrival or at a
    /// later retitle, and leaves it whole.
    @Test(
        "a tiled window takes nothing from a closed namesake",
        arguments: Leave.allCases
    )
    func namesakeKeepsItsMemory(how: Leave) {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        let twin = WindowID(2)
        arrive(core)
        arrive(core, twin)
        core.state.setFloating(twin, true)
        core.state.setSticky(twin, .global)
        leave(core, how)
        close(core, twin)
        #expect(core.state.rememberedFloating.count == 1)
        arrive(core)
        #expect(floats(core) == false)
        #expect(sticky(core) == StickyScope.none)
        core.handle(.windowTitleChanged(id, "Elsewhere"))
        core.handle(.windowTitleChanged(id, "Doc"))
        #expect(floats(core) == false)
        #expect(sticky(core) == StickyScope.none)
        arrive(core, WindowID(3))
        #expect(floats(core, WindowID(3)) == true)
        #expect(sticky(core, WindowID(3)) == .global)
    }

    /// A window the boot found on a hidden Desktop was never folded,
    /// so it has no record; the ledger names it as a return.
    @Test("a boot-seeded away window takes nothing from a namesake")
    func seededAwayTakesNothing() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        let twin = WindowID(2)
        core.state.awayWindows[id] = AwayWindow(
            id: id,
            pid: Self.pid,
            appName: "App",
            appBundleID: nil,
            title: "Doc",
            nativeSpace: 4
        )
        arrive(core, twin)
        core.state.setFloating(twin, true)
        close(core, twin)
        arrive(core)
        #expect(floats(core) == false)
        #expect(core.state.rememberedFloating.count == 1)
    }

    @Test("an id reused by another process takes nothing")
    func otherPidTakesNothing() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        arrive(core)
        core.state.setFloating(id, true)
        core.state.setSticky(id, .global)
        core.state.stickyReachOverrides[id] = true
        leave(core, .hide)
        arrive(core, pid: Self.pid + 1)
        #expect(floats(core) == false)
        #expect(sticky(core) == StickyScope.none)
        #expect(core.state.stickyReachOverrides.isEmpty)
        #expect(core.state.keptIntents.isEmpty)
    }

    /// Detection wins (#1810): the float is spent, so the rule
    /// removed later tiles the window.
    @Test("a rule's float takes no hand float back")
    func ruleFloatTakesNone() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        arrive(core)
        core.state.setFloating(id, true)
        leave(core, .desktopSwitch)
        arrive(core, title: "Other", .floats(.rule))
        #expect(floats(core) == true)
        #expect(core.state.userFloated.isEmpty)
        core.handle(.windowFloatChanged(id, isFloating: false))
        #expect(floats(core) == false)
    }

    /// The slot owns a pocket window's flags (#2446); its reach pin
    /// is the window's own.
    @Test("a pocket window keeps its slot's flags and its pin")
    func pocketKeepsTheSlot() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        arrive(core)
        core.state.setFloating(id, true)
        let marked = core.state.markPocketWindow(id)
        #expect(marked)
        core.state.stickyReachOverrides[id] = false
        leave(core, .hide)
        arrive(core, title: "Other")
        #expect(core.state.pocketPhase(of: id) == .out)
        #expect(sticky(core) == .global)
        #expect(core.state.userFloated.isEmpty)
        #expect(core.state.stickyReachOverrides[id] == false)
        // Its close leaves nothing for a reopen.
        close(core, id)
        #expect(core.state.rememberedSticky.isEmpty)
        #expect(core.state.rememberedFloating.isEmpty)
        #expect(core.state.keptIntents.isEmpty)
    }

    @Test("tiling a returned window leaves a namesake's memory")
    func tileLeavesTheNamesake() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        let twin = WindowID(2)
        arrive(core)
        arrive(core, twin)
        core.state.setFloating(twin, true)
        leave(core, .desktopSwitch)
        close(core, twin)
        arrive(core)
        core.state.setFloating(id, true)
        core.state.setFloating(id, false)
        #expect(core.state.rememberedFloating.count == 1)
    }

    /// The overview and `move_to_desktop` refuse an away sticky
    /// window a named Space off this record, whatever its title now.
    @Test("an away window reads sticky from its own record")
    func awayReadsTheRecord() throws {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        let twin = WindowID(2)
        arrive(core)
        arrive(core, twin)
        core.state.setSticky(id, .global)
        leave(core, .desktopSwitch)
        leave(core, .desktopSwitch, twin)
        let away = try #require(core.state.awayWindows[id])
        #expect(core.awayIsSticky(away))
        let other = try #require(core.state.awayWindows[twin])
        #expect(!core.awayIsSticky(other))
        // A reused id of another process reads nothing.
        #expect(!core.state.keepsSticky(id, pid: Self.pid + 1))
    }
}
