import Foundation
import Testing

@testable import KiwiDeskCore

/// `focus_space_and_show_lineup` (#4528): one switch shows the lineup
/// and the focus lands in the Space asked for. One screen of two
/// areas: Project is 1 and 2, Mail 4 and 3.
@Suite("focus_space_and_show_lineup (#4528)", .serialized)
@MainActor
struct LineupLandingTests {
    private static let verb = KiwiCore.focusSpaceShowingLineupCommand

    private func run(
        _ desk: LineupDesk,
        _ args: JSONValue...
    ) -> CommandResponse {
        desk.core.execute(Self.verb, args: args)
    }

    @Test("the focus lands in the Space, off the lineup's focus cell")
    func landsOffFocus() throws {
        for space in ["4", "3"] {
            let desk = try LineupDesk.make()
            var switches = 0
            desk.core.bus.addSink { event, _ in
                if event == .spaceChange { switches += 1 }
            }
            #expect(
                run(desk, .string(space), .string("Mail")).isSuccess
            )
            #expect(desk.shown == ["4", "3"])
            #expect(desk.lineup == "Mail")
            #expect(
                desk.core.state.workspaces.activeSpace == SpaceID(space)
            )
            #expect(switches == 1)
        }
    }

    @Test("without a name it takes the one a move would")
    func picks() throws {
        for name in [JSONValue.null, .string("")] {
            let desk = try LineupDesk.make()
            #expect(run(desk, .string("3"), name).isSuccess)
            #expect(desk.lineup == "Mail")
        }
        let desk = try LineupDesk.make()
        #expect(run(desk, .string("3")).isSuccess)
        #expect(desk.lineup == "Mail")
    }

    @Test("a lineup without the Space shows nothing")
    func refuses() throws {
        let desk = try LineupDesk.make()
        let before = desk.shown
        #expect(!run(desk, .string("3"), .string("Project")).isSuccess)
        #expect(!run(desk, .string("6")).isSuccess)
        #expect(!run(desk, .string("3"), .string("No such")).isSuccess)
        #expect(!run(desk).isSuccess)
        #expect(desk.shown == before)
    }

    @Test("the overview's door sends the Space with the lineup")
    func door() throws {
        let desk = try LineupDesk.make()
        #expect(desk.core.overviewShow(lineup: "Mail", landingOn: "3"))
        #expect(desk.core.state.workspaces.activeSpace == "3")
        #expect(!desk.core.overviewShow(lineup: "Mail", landingOn: "1"))
    }

    @Test("a deleted Space takes the call with it, as it takes a move's")
    func deletedSpace() {
        for verb in [Self.verb, KiwiCore.moveFollowingLineupCommand] {
            for call in [#"("5", "Mail")"#, "(5)", #"("5", nil)"#] {
                let lua = "KiwiDesk." + verb + call
                #expect(SpaceLuaArg.names(lua, ["5"]), "\(lua)")
                #expect(!SpaceLuaArg.names(lua, ["6"]), "\(lua)")
            }
        }
    }

    @Test("a rename reaches both of its names, and only plain ones")
    func rename() {
        let call = "KiwiDesk.\(Self.verb)"
        let names = PageRenames(spaces: ["5": "6"], lineups: ["Mail": "Post"])
        #expect(
            names.renamed(call + #"("5", "Mail")"#)
                == call + #"("6", "Post")"#
        )
        #expect(
            SpaceLuaArg.rename(in: call + "(5)", from: "5", to: "6")
                == call + #"("6")"#
        )
        #expect(LineupLuaArg.named(in: call + #"("5", nil)"#) == nil)
        #expect(LineupLuaArg.named(in: call + #"("5", "a" .. x)"#) == nil)
        // No plain Show lineup row, whose rebuild would drop the Space.
        #expect(LineupLuaArg.target(of: call + #"("5", "Mail")"#) == nil)
        #expect(SpaceLuaArg.names(call + #"("5", "Mail")"#, ["5"]))
    }
}
