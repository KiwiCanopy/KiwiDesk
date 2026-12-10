import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `focus_space_or_lineup_last` (#3821 ruling 24): a press reverts
/// the last switch, a Space's or a lineup's, every area it changed
/// included, and the next press goes forward again.
@Suite("Last Space or lineup (#3821)", .serialized)
@MainActor
struct SpaceOrLineupLastTests {
    @Test("after a lineup over a lineup, the first comes back")
    func afterALineupSwitch() throws {
        let desk = try LineupDesk.make()
        desk.show("Mail")
        #expect(desk.press() == ["1", "2"])
        #expect(desk.lineup == "Project")
        #expect(desk.press() == ["4", "3"])
        #expect(desk.lineup == "Mail")
        #expect(desk.press() == ["1", "2"])
    }

    @Test("after a Space switch, the Space before comes back")
    func afterASpaceSwitch() throws {
        let desk = try LineupDesk.make()
        desk.show("Mail")
        desk.go("6")
        desk.go("2")
        #expect(desk.press() == ["4", "6"])
        #expect(desk.press() == ["4", "2"])
        #expect(desk.press() == ["4", "6"])
    }

    /// The left area has a history of its own, and the history
    /// setting picks no area either way.
    @Test(
        "a focus move alone is no switch",
        arguments: SpaceHistoryKind.allCases
    )
    func focusMoveIsNoSwitch(_ kind: SpaceHistoryKind) throws {
        let desk = try LineupDesk.make(kind)
        desk.go("5")
        desk.go("4")
        desk.go("2")
        desk.go("6")
        desk.go("4")
        try #require(desk.shown == ["4", "6"] && desk.focused == "4")
        #expect(desk.press() == ["4", "2"])
        #expect(desk.focused == "2")
        #expect(desk.press() == ["4", "6"])
        // The focus before that press: the user had moved it left.
        #expect(desk.focused == "4")
    }

    @Test(
        "after a hand switch broke a lineup, it comes back whole",
        arguments: [false, true]
    )
    func afterAHandSwitch(focusCell: Bool) throws {
        let desk = try LineupDesk.make(mailFocus: focusCell)
        desk.show("Mail")
        desk.go("6")
        try #require(desk.lineup == nil)
        for _ in 0..<2 {
            #expect(desk.press() == ["4", "3"])
            #expect(desk.lineup == "Mail")
            #expect(desk.press() == ["4", "6"])
            #expect(desk.focused == "6")
        }
    }

    /// 5·6 with the focus on either, then Mail, whose focus cell is
    /// the left area, over it.
    @Test(
        "after a lineup over a mix, the mix and its focus come back",
        arguments: ["5", "6"],
        [false, true]
    )
    func afterALineupOverAMix(focus: String, moved: Bool) throws {
        let desk = try LineupDesk.make(mailFocus: true)
        for space in focus == "5" ? ["6", "5"] : ["5", "6"] {
            desk.go(space)
        }
        desk.show("Mail")
        try #require(desk.shown == ["4", "3"])
        if moved { desk.go("3") }
        var switches = 0
        desk.core.bus.addSink { event, _ in
            if event == .spaceChange { switches += 1 }
        }
        #expect(desk.press() == ["5", "6"])
        #expect(desk.focused == focus)
        #expect(desk.lineup == nil)
        #expect(desk.press() == ["4", "3"])
        #expect(desk.lineup == "Mail")
        #expect(desk.press() == ["5", "6"])
        #expect(switches == 3)
    }

    /// A partial lineup a wider one contains shows whole under it.
    @Test("a lineup inside the one shown is no way back")
    func containedLineup() throws {
        let desk = try LineupDesk.make()
        desk.define("Left", ["1", nil])
        desk.go("6")
        try #require(desk.lineup == "Left")
        desk.show("Project")
        #expect(desk.press() == ["1", "6"])
        #expect(desk.press() == ["1", "2"])
        #expect(desk.lineup == "Project")
    }

    /// Wide shows whole whenever Project does here, and is defined
    /// first, so the Spaces alone would name it.
    @Test("the lineup that was current is current again")
    func currentLineupComesBack() throws {
        let desk = try LineupDesk.make(third: true)
        desk.core.execute("delete_lineup", args: [.string("Project")])
        desk.define("Wide", ["1", "2", "7"])
        desk.define("Project", ["1", "2", nil])
        desk.define("Side", [nil, "3", "8"])
        desk.show("Project")
        desk.show("Side")
        #expect(desk.press() == ["1", "2", "7"])
        #expect(desk.lineup == "Project")
        #expect(desk.press() == ["1", "3", "8"])
        #expect(desk.lineup == "Side")
    }

    /// Project covers the left two areas, Side the right two.
    @Test("a lineup comes back with the area it leaves out")
    func outsideAreaComesBack() throws {
        let desk = try LineupDesk.make(third: true)
        desk.define("Side", [nil, "3", "8"])
        desk.show("Side")
        try #require(desk.shown == ["1", "3", "8"])
        #expect(desk.press() == ["1", "2", "7"])
        #expect(desk.lineup == "Project")
        #expect(desk.press() == ["1", "3", "8"])
        #expect(desk.lineup == "Side")
    }

    @Test("a Space that left its area does nothing, the rest comes back")
    func movedSpace() throws {
        let desk = try LineupDesk.make()
        desk.go("6")
        desk.go("5")
        desk.show("Mail")
        desk.core.state.workspaces.assign(SpaceID(5), to: desk.areas[1])
        #expect(desk.press() == ["4", "6"])
        #expect(desk.focused == "4")
    }

    @Test("a deleted Space does nothing, the rest comes back")
    func deletedSpace() throws {
        let desk = try LineupDesk.make()
        desk.go("6")
        desk.go("5")
        desk.show("Mail")
        desk.core.execute("delete_space", args: [.string("5")])
        try #require(desk.core.state.workspaces[SpaceID(5)] == nil)
        #expect(desk.press() == ["4", "6"])
        #expect(desk.focused == "4")
    }

    @Test("a Space made anew under a deleted one's name stays away")
    func recreatedSpace() throws {
        let desk = try LineupDesk.make()
        desk.go("6")
        desk.go("5")
        desk.show("Mail")
        desk.core.execute("delete_space", args: [.string("5")])
        desk.core.state.workspaces.ensureSpace(SpaceID(5))
        desk.core.state.workspaces.assign(SpaceID(5), to: desk.areas[0])
        #expect(desk.press() == ["4", "6"])
    }

    @Test("a switch no pass has noted yet counts")
    func unnotedSwitchCounts() throws {
        let desk = try LineupDesk.make()
        desk.go("6")
        desk.core.state.workspaces.show(SpaceID(3), on: desk.areas[1])
        #expect(desk.press() == ["1", "6"])
    }

    @Test("with nothing to return to, it refuses and bumps")
    func refusesAtNothing() throws {
        let desk = try LineupDesk.make()
        let id = WindowID(1)
        desk.core.state.windows.upsert(
            ManagedWindow(id: id, pid: 1, appName: "A")
        )
        desk.core.state.workspaces.add(id, to: SpaceID(1))
        desk.core.state.workspaces.focus(id, in: SpaceID(1))
        var bumps: [Direction] = []
        desk.core.borders.deadEndProbe = { bumps.append($1) }
        #expect(
            desk.core.execute(LineupDesk.verb).error
                == "no last Space or lineup to show"
        )
        #expect(desk.shown == ["1", "2"])
        #expect(bumps == [.left])
    }
}
