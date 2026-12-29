import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The screen wins over a window that moved (#1010), never over one a
/// screen change left where it stands (#4451). Pure state: the test
/// answers where the window stands.
@Suite("Arrival after a screen change (#4451)")
struct ScreenChangeArrivalTests {
    private let main = DisplayID(1)
    private let second = DisplayID(2)
    private let third = DisplayID(3)
    private let mover = ManagedWindow(id: WindowID(11), pid: 100, appName: "A")

    /// Space 1 on the main screen, 5 and 6 on the second, 9 on the
    /// third. The second shows 6; the mover left Space 5.
    private func departed(from home: String = "5") -> StateCoordinator {
        var state = StateCoordinator(defaultSpace: SpaceID("1"))
        for (index, id) in [main, second, third].enumerated() {
            state.workspaces.upsertDisplay(
                Display(
                    id: id,
                    name: "Screen \(index)",
                    frame: CGRect(
                        x: 2000 * index,
                        y: 0,
                        width: 2000,
                        height: 1000
                    )
                )
            )
        }
        for (space, screen) in [
            ("1", main), ("5", second), ("6", second), ("9", third),
        ] {
            state.workspaces.ensureSpace(SpaceID(space))
            state.workspaces.assign(SpaceID(space), to: screen)
        }
        leave(&state, from: home)
        state.workspaces.activate(SpaceID("9"))
        state.workspaces.activate(SpaceID("6"))
        state.workspaces.activate(SpaceID("1"))
        return state
    }

    private func leave(_ state: inout StateCoordinator, from home: String) {
        state.workspaces.activate(SpaceID(home))
        state.apply(.windowCreated(mover))
        #expect(state.workspaces.space(of: mover.id) == SpaceID(home))
        state.apply(.windowDestroyed(mover.id, wasMinimized: false))
    }

    /// One screen change; the mover stands on `screen` once `settled`.
    private func change(
        _ state: inout StateCoordinator,
        left: Set<DisplayID> = [],
        arrived: Set<DisplayID> = [],
        on screen: DisplayID?,
        settled: Bool = true
    ) {
        state.noteScreenChange(left: left, arrived: arrived)
        if settled { state.settleScreenChange { _ in screen } }
    }

    /// The second screen goes and comes back; the mover stands on
    /// `screen` from the unplug on.
    private func replug(
        _ state: inout StateCoordinator,
        landingOn screen: DisplayID? = DisplayID(1)
    ) {
        change(&state, left: [second], on: screen)
        change(&state, arrived: [second], on: screen)
    }

    @discardableResult
    private func arrive(
        _ state: inout StateCoordinator,
        on screen: DisplayID?
    ) -> AppliedEffects {
        state.arrivalDisplay = screen
        return state.apply(.windowCreated(mover))
    }

    private func home(_ state: StateCoordinator) -> SpaceID? {
        state.workspaces.space(of: mover.id)
    }

    @Test("a window the replug left behind goes home")
    func leftBehindGoesHome() {
        var state = departed()
        replug(&state)
        let effects = arrive(&state, on: main)
        #expect(home(state) == SpaceID("5"))
        #expect(effects.rehomedToScreenSpace == nil)
        #expect(effects.keptThroughScreenChange == SpaceID("5"))
    }

    @Test("a window that went away while unplugged goes home")
    func departedWhileUnplugged() {
        var state = departed()
        change(&state, arrived: [second], on: main)
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("5"))
    }

    @Test("a window moved since the replug follows its screen")
    func movedSinceFollows() {
        var state = departed()
        replug(&state)
        let effects = arrive(&state, on: third)
        #expect(home(state) == SpaceID("9"))
        #expect(effects.keptThroughScreenChange == nil)
    }

    /// The user's move is still pending when another screen changes.
    @Test("a move before an unrelated change follows its screen")
    func movedBeforeAnUnrelatedChange() {
        var state = departed()
        replug(&state, landingOn: second)
        change(&state, left: [third], on: main)
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("1"))
    }

    /// The screen it stood on went, so macOS moved it, not the user.
    @Test("a second unplug keeps the note", arguments: [true, false])
    func secondUnplugKeeps(settled: Bool) {
        var state = departed()
        replug(&state, landingOn: third)
        change(&state, left: [third], on: main, settled: settled)
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("5"))
    }

    /// macOS moves a window onto a screen that came back.
    @Test("another screen's return keeps the note", arguments: [true, false])
    func otherScreensReturnKeeps(settled: Bool) {
        var state = departed()
        change(&state, left: [second], on: main)
        state.workspaces.assign(SpaceID("5"), to: main)
        change(&state, arrived: [third], on: third, settled: settled)
        arrive(&state, on: third)
        #expect(home(state) == SpaceID("5"))
    }

    @Test("the note ends at the arrival")
    func arrivalConsumes() {
        var state = departed()
        replug(&state)
        arrive(&state, on: main)
        #expect(state.screenChangePlacements.isEmpty)
    }

    @Test("a fresh departure carries no note")
    func departureEndsTheNote() {
        var state = departed()
        arrive(&state, on: second)
        state.screenChangePlacements[mover.id] = .init(
            on: main,
            returned: [second],
            homeLeft: true
        )
        state.apply(.windowDestroyed(mover.id, wasMinimized: false))
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("1"))
    }

    @Test("a Space whose screen never left yields to the screen")
    func untouchedHomeYields() {
        var state = departed(from: "9")
        replug(&state)
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("1"))
    }

    @Test("KiwiDesk's own Desktop move ends the note")
    func ownMoveEndsTheNote() {
        var state = departed()
        replug(&state)
        state.fileAwayMove(mover.id, named: nil, home: nil)
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("1"))
    }

    /// The held Space takes a number while its screen is away and
    /// its own again on the return; the window's note rides along.
    @Test("a renumbered Space keeps the note")
    func renumberKeepsTheNote() {
        var state = departed()
        change(&state, left: [second], on: main)
        state.renameRememberedSpace(SpaceID("5"), to: SpaceID("8"))
        #expect(state.screenChangePlacements[mover.id]?.homeLeft == true)
        change(&state, arrived: [second], on: main)
        state.refileAway(of: mover.id, to: SpaceID("5"))
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("5"))
    }

    /// Its Space is held on the main screen while macOS put the
    /// window on the third one.
    @Test("a window arriving while unplugged stays in its Space")
    func arrivesWhileUnplugged() {
        var state = departed()
        change(&state, left: [second], on: third)
        state.workspaces.assign(SpaceID("5"), to: main)
        arrive(&state, on: third)
        #expect(home(state) == SpaceID("5"))
    }

    @Test("a window whose screen was not read follows its screen")
    func unreadFollows() {
        var state = departed()
        replug(&state, landingOn: nil)
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("1"))
    }

    /// Unread at the unplug, the window still counts as one whose
    /// screen went away once a later change reads it.
    @Test("an unread change keeps what it learned")
    func unreadKeepsTheRest() {
        var state = departed()
        change(&state, left: [second], on: nil)
        change(&state, arrived: [third], on: main)
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("5"))
    }

    /// Where it stands is no evidence before the settle.
    @Test("an arrival before the settle keeps a Space whose screen changed")
    func arrivesBeforeTheSettle() {
        for screen in [main, second, third] {
            var state = departed()
            state.noteScreenChange(left: [], arrived: [second])
            arrive(&state, on: screen)
            #expect(home(state) == SpaceID("5"))

            state = departed()
            state.noteScreenChange(left: [second], arrived: [])
            state.workspaces.assign(SpaceID("5"), to: main)
            arrive(&state, on: screen)
            #expect(home(state) == SpaceID("5"))
        }
    }

    @Test("an unrelated open change leaves a user's move alone")
    func unrelatedOpenChange() {
        var state = departed()
        replug(&state, landingOn: second)
        state.noteScreenChange(left: [], arrived: [third])
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("1"))
    }

    /// The screen it stood on left in the first of two reports, so
    /// the second one must not take macOS's move for the user's.
    @Test("two reports before one settle count as one change")
    func twoReportsOneSettle() {
        var state = departed()
        change(&state, arrived: [second], on: third)
        state.noteScreenChange(left: [third], arrived: [])
        state.noteScreenChange(left: [], arrived: [DisplayID(4)])
        state.settleScreenChange { _ in main }
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("5"))
    }

    @Test("a return reported ahead of another one is kept")
    func firstOfTwoReturns() {
        var state = departed()
        state.noteScreenChange(left: [], arrived: [second])
        state.noteScreenChange(left: [], arrived: [third])
        state.settleScreenChange { _ in main }
        let note = state.screenChangePlacements[mover.id]
        #expect(note?.returned == [second, third])
        #expect(note?.open == nil)
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("5"))
    }

    @Test("a restored filing ends the note")
    func restoredFilingEndsTheNote() {
        var state = departed()
        replug(&state)
        state.remember(mover.id, in: SpaceID("5"))
        #expect(state.screenChangePlacements.isEmpty)
    }

    /// A deleted Space is no home to keep, so the screen decides.
    @Test("a deleted Space yields to the area landed on")
    func deletedSpaceYields() throws {
        var state = departed()
        let area = try splitMain(&state)
        replug(&state)
        state.workspaces.removeSpace(SpaceID("5"))
        state.arrivalPlacement = area
        let effects = arrive(&state, on: main)
        #expect(effects.keptThroughScreenChange == nil)
        #expect(home(state) == SpaceID("1"))
    }

    @Test("a closed window is noted nowhere")
    func closedIsSkipped() {
        var state = departed()
        state.rememberClosedDeparture(mover.id)
        replug(&state)
        #expect(state.screenChangePlacements.isEmpty)
    }

    /// Back in its own Space, not the one macOS put it beside.
    @Test("a split screen's area counts like the screen")
    func splitScreen() throws {
        var state = departed()
        let area = try splitMain(&state)
        replug(&state)
        state.arrivalPlacement = area
        arrive(&state, on: main)
        #expect(home(state) == SpaceID("5"))
    }

    /// Splits the main screen; its first area, showing Space 1.
    private func splitMain(
        _ state: inout StateCoordinator
    ) throws -> PlacementID {
        let split = try #require(
            ScreenSplit.whole(width: 2000, height: 1000)
                .splitting(0, .sideBySide)
        )
        let wide = try #require(state.workspaces.displays[main])
        state.workspaces.setAreaSplits([wide.fingerprint: split])
        state.workspaces.upsertDisplay(wide)
        let area = try #require(
            state.workspaces.placements(of: main).first
        ).id
        state.workspaces.assign(SpaceID("1"), to: area)
        state.workspaces.activate(SpaceID("1"))
        return area
    }
}
