import AppKit
import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// The #292 preflight's "no focus anchor" clause names an EMPTY
/// ACTIVE Space when that is why the anchor is missing (#1336):
/// after `move_to_desktop` and `focus_desktop` the window
/// `get_state` marks focused sits in a Space that is not active,
/// so "no managed window is currently focused" named the wrong
/// fact. The refusal says which Space is empty, where the marked
/// window is, and the `focus_space` that brings it under the
/// verb — the same sentence on the log and the response.
@Suite("An empty active Space names itself (#1336)", .serialized)
@MainActor
struct EmptyActiveSpaceRefusalTests {
    private static let displayA = DisplayID(1)
    private static let displayB = DisplayID(2)

    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-empty-space-\(UUID().uuidString)"
                )
        )
        return core
    }

    private func addWindow(
        _ core: KiwiCore,
        _ raw: UInt32,
        pid: pid_t,
        app: String = "App"
    ) {
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: WindowID(raw), pid: pid, appName: app)
            )
        )
    }

    /// Pins one screen so the fixture states the display the
    /// same-screen clause reads (tests.md, #531).
    private func pinDisplay(
        _ core: KiwiCore,
        _ id: DisplayID,
        spaces: [String]
    ) {
        core.state.workspaces.upsertDisplay(
            Display(
                id: id,
                name: "\(id.raw)",
                frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
            )
        )
        for space in spaces {
            core.state.workspaces.assign(SpaceID(space), to: id)
        }
    }

    /// The device shape (owner, 2026-09-08): the window marked
    /// focused in Space 1, the ACTIVE Space 2 empty.
    private func arriveOnEmptySpace(
        _ core: KiwiCore,
        pid: pid_t
    ) {
        addWindow(core, 1, pid: pid, app: "Finder")
        core.execute("focus_space", args: [.string("2")])
        pinDisplay(core, Self.displayA, spaces: ["1", "2"])
        #expect(core.activeSpace?.id == SpaceID("2"))
        #expect(core.focusedWindowID == nil)
        #expect(core.state.workspaces[SpaceID("1")]?.focused == WindowID(1))
    }

    @Test("The refusal names the empty Space and the marked window")
    func refusalNamesTheEmptySpace() {
        let core = makeCore()
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        arriveOnEmptySpace(core, pid: 1)
        core.frontmostPIDProvider = { 1 }
        let response = core.execute(
            "move_to_desktop",
            args: [.number(1)]
        )
        #expect(!response.isSuccess)
        #expect(
            response.error
                == "the active Space 2 is empty; the focused window "
                + "(Finder) is in Space 1 — focus_space 1 first"
        )
        // The log carries the same sentence, under the clause
        // that fired, so a trace reads as the response does.
        #expect(
            logs.contains {
                $0.contains("denied move_to_desktop — anchor none, ")
                    && $0.contains(
                        "no focus anchor — the active Space 2 is empty"
                    )
            }
        )
    }

    /// The follow twin declines through the same clause with
    /// the same sentence — the two verbs never disagree about
    /// how to decline (owner, 2026-09-08).
    @Test("The follow verb declines with the same sentence")
    func followDeclinesAlike() {
        let core = makeCore()
        arriveOnEmptySpace(core, pid: 1)
        core.frontmostPIDProvider = { 1 }
        let response = core.execute(
            "move_to_desktop_and_follow",
            args: [.number(1)]
        )
        #expect(!response.isSuccess)
        #expect(
            response.error?.hasPrefix("the active Space 2 is empty; ")
                == true
        )
    }

    /// The recovery the refusal names: once the Space holding
    /// the window is active, the preflight lets the verb through.
    @Test("focus_space on the named Space lifts the refusal")
    func focusSpaceLiftsTheRefusal() {
        let core = makeCore()
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        let pid = getpid()
        arriveOnEmptySpace(core, pid: pid)
        guard let observer = AXApplicationObserver(pid: pid) else {
            Issue.record("could not create a self AX observer")
            return
        }
        core.eventLoop.observers[pid] = observer
        core.frontmostPIDProvider = { pid }
        core.execute("focus_space", args: [.string("1")])
        logs.removeAll()
        let response = core.execute(
            "move_to_desktop",
            args: [.number(1)]
        )
        // The verb itself may refuse (no Desktop bridge in a unit
        // test); the preflight no longer does.
        #expect(
            response.error?.hasPrefix("the active Space") != true
        )
        #expect(!logs.contains { $0.contains("preflight (#292)") })
    }

    /// An active Space with members but no focus slot is the
    /// generic clause: nothing is parked elsewhere for the user
    /// to see, so the limitations table's sentence stands.
    @Test("A populated Space without a focus keeps the generic sentence")
    func populatedSpaceKeepsGeneric() {
        let core = makeCore()
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        addWindow(core, 1, pid: 1)
        // A bare re-add clears the focus slot and `lastFocused`
        // while the member stays.
        core.state.workspaces.add(WindowID(1), to: SpaceID("1"))
        #expect(core.focusedWindowID == nil)
        #expect(core.activeSpace?.windows == [WindowID(1)])
        core.frontmostPIDProvider = { 1 }
        let response = core.execute(
            "move_to_desktop",
            args: [.number(1)]
        )
        #expect(
            response.error == "no window is focused"
        )
        #expect(
            logs.contains {
                $0.hasSuffix("anchor none, no focus anchor")
            }
        )
    }

    /// An empty active Space with nothing marked anywhere says
    /// only that it is empty.
    @Test("An empty Space with no marked window names no recovery")
    func emptySpaceAloneNamesNoRecovery() {
        let core = makeCore()
        core.execute("focus_space", args: [.string("2")])
        core.frontmostPIDProvider = { 1 }
        let response = core.execute(
            "move_to_desktop",
            args: [.number(1)]
        )
        #expect(response.error == "the active Space 2 is empty")
    }

    /// A Space on ANOTHER screen lays its windows out there, so
    /// its focused member is never the window the user sees
    /// parked on this one.
    @Test("A Space on another screen is never named")
    func otherScreenSpaceIsNeverNamed() {
        let core = makeCore()
        addWindow(core, 1, pid: 1, app: "Finder")
        core.execute("focus_space", args: [.string("2")])
        pinDisplay(core, Self.displayA, spaces: ["2"])
        pinDisplay(core, Self.displayB, spaces: ["1"])
        core.frontmostPIDProvider = { 1 }
        let response = core.execute(
            "move_to_desktop",
            args: [.number(1)]
        )
        #expect(response.error == "the active Space 2 is empty")
    }

    /// Two sibling Spaces each marking a focus, in Space order
    /// [1, 3, 2]: the one holding `lastFocused` — the window that
    /// last held the system focus — is named even where it is
    /// the LATER Space, so the clause is told from the order
    /// fallback below.
    @Test("lastFocused's Space outranks another marked Space")
    func lastFocusedSpaceOutranks() {
        let core = makeCore()
        addWindow(core, 1, pid: 1, app: "Finder")
        addWindow(core, 2, pid: 2, app: "Mail")
        core.moveWindow(
            WindowID(2),
            to: SpaceID("3"),
            follow: false,
            origin: .declaration
        )
        core.execute("focus_space", args: [.string("2")])
        pinDisplay(core, Self.displayA, spaces: ["1", "2", "3"])
        // Space 1 marks 1, Space 3 marks 2; the last honored
        // focus is window 2, in the later-created Space.
        core.state.workspaces.focus(WindowID(2), in: SpaceID("3"))
        #expect(core.state.workspaces.lastFocused == WindowID(2))
        #expect(
            core.state.workspaces.allSpaces.map(\.id)
                == [SpaceID("1"), SpaceID("3"), SpaceID("2")]
        )
        core.frontmostPIDProvider = { 1 }
        let response = core.execute(
            "move_to_desktop",
            args: [.number(1)]
        )
        #expect(
            response.error
                == "the active Space 2 is empty; the focused window "
                + "(Mail) is in Space 3 — focus_space 3 first"
        )
    }

    /// With `lastFocused` in no marked sibling — here a Space on
    /// the other screen — the first marked Space in Space order
    /// is named.
    @Test("Without lastFocused among them, Space order decides")
    func spaceOrderIsTheFallback() {
        let core = makeCore()
        addWindow(core, 1, pid: 1, app: "Finder")
        addWindow(core, 2, pid: 2, app: "Mail")
        core.moveWindow(
            WindowID(2),
            to: SpaceID("3"),
            follow: false,
            origin: .declaration
        )
        addWindow(core, 5, pid: 5, app: "Notes")
        core.moveWindow(
            WindowID(5),
            to: SpaceID("5"),
            follow: false,
            origin: .declaration
        )
        core.execute("focus_space", args: [.string("2")])
        pinDisplay(core, Self.displayA, spaces: ["1", "2", "3"])
        pinDisplay(core, Self.displayB, spaces: ["5"])
        core.state.workspaces.focus(WindowID(5), in: SpaceID("5"))
        #expect(core.state.workspaces.lastFocused == WindowID(5))
        core.frontmostPIDProvider = { 1 }
        let response = core.execute(
            "move_to_desktop",
            args: [.number(1)]
        )
        #expect(
            response.error
                == "the active Space 2 is empty; the focused window "
                + "(Finder) is in Space 1 — focus_space 1 first"
        )
    }

    /// The recovery names a verb by a literal nothing else ties
    /// to the catalogue (#1033's class): pin the word the
    /// sentence spells against `APIReference.dispatchable`, so a
    /// rename of `focus_space` reds here.
    @Test("The recovery verb is a catalogued command")
    func recoveryVerbIsCatalogued() {
        let core = makeCore()
        arriveOnEmptySpace(core, pid: 1)
        core.frontmostPIDProvider = { 1 }
        let error =
            core.execute("move_to_desktop", args: [.number(1)]).error
            ?? ""
        let recovery = error.components(separatedBy: " — ").last ?? ""
        let verb = recovery.split(separator: " ").first.map(String.init)
        #expect(verb == "focus_space")
        #expect(verb.map(APIReference.dispatchable.contains) == true)
    }

    /// Under All screens a focus key on an empty Space passes the
    /// preflight only where it hops (#2493): with one screen there
    /// is nowhere to go, so the sentence still answers, as under Off.
    /// The hop's own pass is `FocusWrapScreensTests`'.
    @Test("a focus key with nowhere to hop keeps the sentence")
    func oneScreenFocusKeepsTheSentence() {
        let core = makeCore()
        arriveOnEmptySpace(core, pid: 1)
        core.frontmostPIDProvider = { 1 }
        #expect(core.focusWrap.mode == .allScreens)
        let all = core.execute("focus", args: [.string("right")])
        #expect(all.error?.contains("is empty") == true)
        core.execute("set_focus_wrap", args: [.string("off")])
        let off = core.execute("focus", args: [.string("right")])
        #expect(off.error?.contains("is empty") == true)
    }
}
