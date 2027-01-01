import Foundation
import Testing

/// `scripts/test-desk` gives back what its swap took: the sizes `up`
/// filed, and a Control key KiwiDesk 6.4.0 left held (#4522), on
/// `TestDeskStub`'s stub bundles and keys.
@Suite("test-desk gives back sizes and lets go of keys")
struct ExecTestsTestDeskSizes {
    /// The stub's windows already have their size, so nothing is sent.
    private func file(_ desk: TestDeskStub) throws {
        try Data(
            #"""
            [{"desktop": 1, "space": "1",
              "sizes": {"7": [748, 900], "8": [748, 900]}}]
            """#
            .utf8
        ).write(to: desk.sizes)
    }

    @Test("down gives the filed sizes back to the owner's KiwiDesk")
    func downRestores() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        try file(desk)
        try Data(
            #"""
            {"desktop": 1, "active_space": "1",
             "windows": [{"id": 7, "floating": false},
                         {"id": 8, "floating": false}],
             "spaces": [{"id": "1", "mode": "scrolling",
                         "windows": [7, 8], "focused": 7}]}
            """#.utf8
        ).write(to: desk.state)
        try desk.tiles(
            #"""
            [{"id": 7, "frame":
               {"x": 0, "y": 0, "width": 748, "height": 900}},
             {"id": 8, "frame":
               {"x": 758, "y": 0, "width": 748, "height": 900}}]
            """#
        )
        let run = try desk.down()
        #expect(run.status == 0, "\(run.stderr)")
        #expect(!run.stdout.contains("owed"), "\(run.stdout)")
        #expect(!FileManager.default.fileExists(atPath: desk.sizes.path))
    }

    /// The stub answers no `get_state`, as a KiwiDesk still starting.
    @Test("sizes down cannot give back stay filed, and it says so")
    func owedIsSaid() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        try file(desk)
        let run = try desk.down()
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout.contains("scripts/test-desk sizes"))
        #expect(FileManager.default.fileExists(atPath: desk.sizes.path))
    }

    @Test("down --more leaves the sizes for the run's last down")
    func moreLeavesThem() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        try file(desk)
        let run = try desk.down(more: true)
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout.contains("last swap"), "\(run.stdout)")
        #expect(FileManager.default.fileExists(atPath: desk.sizes.path))
    }

    @Test("down lets go of a key left held, unless the Mac is in use")
    func downLeavesAHand() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        try desk.holdControl(idle: 1)
        #expect(try desk.down().stderr.contains("the Mac in use"))
        #expect(desk.controlHeld)
    }

    @Test("down lets go of a Control key nobody holds")
    func downReleasesIdle() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        try desk.holdControl(idle: 30)
        _ = try desk.down()
        #expect(!desk.controlHeld)
    }

    @Test("cli focus_desktop lets go of the Control it left")
    func cliLetsGo() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        try desk.sticksControl()
        let run = try desk.cli(["focus_desktop"])
        #expect(run.status != 0, "the CLI's own status was lost")
        #expect(!desk.controlHeld)
    }

    @Test("cli focus_desktop keeps a Control held before it")
    func cliKeepsAHand() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        try desk.holdControl(idle: 30)
        _ = try desk.cli(["focus_desktop"])
        #expect(desk.controlHeld)
    }
}
