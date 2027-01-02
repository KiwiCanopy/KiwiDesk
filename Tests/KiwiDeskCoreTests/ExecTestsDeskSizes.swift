import Foundation
import Testing

/// `scripts/desk-sizes` carries the sizes a user set by hand in their
/// Scrolling Spaces over the quit `scripts/test-desk` needs, on
/// `DeskSizesStub`'s made-up desk.
@Suite("desk-sizes gives the owner's sizes back")
struct ExecTestsDeskSizes {
    /// A desk recorded, then quit and opened again.
    private func relaunched(
        _ changes: [String: Any] = [:],
        secondScreen: Bool = false
    ) throws -> DeskSizesStub {
        let desk = try DeskSizesStub()
        if secondScreen { try desk.secondScreen() }
        try desk.set(changes)
        let run = try desk.run("record")
        try #require(run.status == 0, "\(run.stdout)\(run.stderr)")
        try desk.relaunch()
        return desk
    }

    private func resizes(_ desk: DeskSizesStub) throws -> [String] {
        try desk.calls().filter { $0.hasPrefix("resize") }
    }

    private func isOwed(_ desk: DeskSizesStub) -> Bool {
        FileManager.default.fileExists(atPath: desk.file.path)
    }

    /// One resize a Space: a second window's would shrink the size
    /// they share again.
    @Test("each Space on each Desktop gets its size from one resize")
    func givesBack() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        let run = try desk.run("restore")
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        // BSP Space 3 shares no size, so it is not recorded.
        let want = ["1/1": 748, "1/2": 600, "2/1": 500, "2/3": 1439]
        #expect(try desk.slots() == want)
        #expect(try resizes(desk).count == 3)
        #expect(try desk.shown() == [1])
        #expect(try desk.read()["active"] as? String == "1")
        #expect(!isOwed(desk))
    }

    /// Screen 2's Desktop is never `get_state`'s `desktop`, and its
    /// Space is never the active one.
    @Test("a second screen gets its size, its Desktop and its Space back")
    func secondScreen() throws {
        let desk = try relaunched(secondScreen: true)
        defer { desk.remove() }
        let run = try desk.run("restore")
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        #expect(try desk.slots() == ["1/1": 748, "2/4": 500])
        #expect(try desk.shown() == [1, 3])
        let now = try desk.read()
        #expect(now["spaceOn"] as? [String: String] == ["1": "1", "2": "5"])
        #expect(now["active"] as? String == "1")
    }

    /// Window 8's app keeps it at 800; here the others are wider, so
    /// the smallest width is not the Space's.
    @Test("the size most windows had is the one given back")
    func sharedSizeWins() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        let odd = #"""
            [{"desktop": 1, "space": "1", "sizes":
              {"7": [900, 1000], "8": [800, 1000], "9": [900, 1000]}}]
            """#
        try Data(odd.utf8).write(to: desk.file)
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/1"] == 900)
    }

    /// `resize` takes a height for a width in a row that runs across.
    @Test("a height that changed moves no width")
    func otherAxisIsLeft() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["height": 960])
        _ = try desk.run("restore")
        #expect(try desk.slots()["1/1"] == 748)
        #expect(try resizes(desk).count == 3)
    }

    @Test("a row that runs down gets its height back")
    func verticalRow() throws {
        let desk = try relaunched(["vertical": true])
        defer { desk.remove() }
        let run = try desk.run("restore")
        #expect(run.status == 0, "\(run.stdout)")
        #expect(try desk.slots()["1/1"] == 748)
        #expect(try resizes(desk).first == "resize y -691")
    }

    /// A reopened KiwiDesk has its layout before the windows follow.
    @Test("windows that still have their old size are resized once")
    func trailingWindows() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        let before = try desk.slots()
        _ = try desk.run("record")
        try desk.relaunch()
        try desk.set(["drawn": before])
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/1"] == 748)
        #expect(try resizes(desk).count == 3)
    }

    /// KiwiDesk counts a resize from the focused window's own size.
    @Test("a window its app keeps small is measured by itself")
    func cappedWindow() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["most": ["7": 1000]])
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/1"] == 748)
        #expect(try resizes(desk).first == "resize x -252")
    }

    /// No command brings a full-screen app back to the front.
    @Test("a full-screen app in front leaves every size owed")
    func fullScreenIsLeft() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set([
            "screens": [
                ["display": 1, "numbers": [1, 2], "shown": NSNull()]
            ]
        ])
        let run = try desk.run("restore")
        #expect(run.status != 0)
        #expect(run.stdout.contains("full-screen app"), "\(run.stdout)")
        #expect(try desk.calls().isEmpty)
        #expect(isOwed(desk))
    }

    @Test("sizes that did not change send no resize")
    func unchangedIsLeft() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        _ = try desk.run("record")
        #expect(try desk.run("restore").status == 0)
        #expect(try resizes(desk).isEmpty)
    }

    @Test("input by somebody else stops it and keeps the record")
    func standsDown() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["idle": -1, "active": "2", "spaceOn": ["1": "2"]])
        let run = try desk.run("restore")
        #expect(run.status != 0)
        #expect(run.stdout.contains("somebody is at the Mac"))
        #expect(try desk.calls().isEmpty)
        try desk.set(["idle": 9999])
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/1"] == 748)
    }

    /// The switch's own keys reset `idle`, a hand's mouse does not.
    @Test("a mouse used during a Desktop switch stops it there")
    func mouseDuringASwitch() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["pointer": 0])
        let run = try desk.run("restore")
        #expect(run.status != 0)
        #expect(run.stdout.contains("somebody is at the Mac"))
        #expect(try desk.calls().last == "focus_desktop 2")
        #expect(try desk.slots()["2/1"] == 1439)
        #expect(isOwed(desk))
    }

    /// The sizes are back, so nothing is owed a second time.
    @Test("a Desktop it cannot go back to fails the run")
    func stuckAwayFails() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["blocked": [1]])
        let run = try desk.run("restore")
        #expect(run.status != 0)
        #expect(run.stdout.contains("not back on Desktop 1"), "\(run.stdout)")
        #expect(try desk.slots()["2/1"] == 500)
        #expect(!isOwed(desk))
    }

    /// KiwiDesk 6.4.0 leaves Control held after `focus_desktop`
    /// (#4522); one held before it is a hand's.
    @Test(
        "a Control the switch left is let go, one held before is not",
        arguments: [false, true]
    )
    func letsGoOfControl(heldBefore: Bool) throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["sticks": true, "control": heldBefore])
        _ = try desk.run("restore")
        #expect(try desk.calls().contains("focus_desktop 2"))
        #expect(try desk.read()["control"] as? Bool == heldBefore)
    }

    @Test("a refused resize is tried once a Space and stays owed")
    func refusalStaysOwed() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["refuses": true])
        let run = try desk.run("restore")
        #expect(run.status != 0)
        #expect(run.stdout.contains("did not come back"), "\(run.stdout)")
        #expect(try resizes(desk).count == 3)
        #expect(try desk.shown() == [1])
        #expect(isOwed(desk))
    }

    @Test("a window still on its way back keeps the size owed")
    func lateWindowStaysOwed() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["late": [21]])
        #expect(try desk.run("restore").status != 0)
        #expect(try desk.slots()["1/2"] == 1439)
        try desk.set(["late": [Int]()])
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/2"] == 600)
    }

    private func file(_ sizes: String, in desk: DeskSizesStub) throws {
        let row = #"[{"desktop": 1, "space": "1", "sizes": {"# + sizes + "}}]"
        try Data(row.utf8).write(to: desk.file)
    }

    /// Without window 9 the two others are a tie, which 800 would win:
    /// the least window 8 allows, not the Space's size.
    @Test("a window still missing counts for the size the others get")
    func missingWindowCounts() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        try file(
            #""7": [900, 1000], "8": [800, 1000], "9": [900, 1000]"#,
            in: desk
        )
        try desk.set(["late": [9]])
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/1"] == 900)
    }

    @Test("a size none of the windows there had waits for one that did")
    func waitsForTheSize() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        var rows = try #require(desk.read()["rows"] as? [String: [Int]])
        rows["1/1"] = [7, 8, 9, 10, 11]
        try desk.set(["rows": rows, "late": [9, 10, 11]])
        try file(
            #""7": [800, 1000], "8": [800, 1000], "9": [900, 1000], "#
                + #""10": [900, 1000], "11": [900, 1000]"#,
            in: desk
        )
        #expect(try desk.run("restore").status != 0)
        #expect(try desk.calls().isEmpty)
        try desk.set(["late": [Int]()])
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/1"] == 900)
    }

    @Test("windows moved to another Space are not waited for")
    func movedWindowsAreNotOwed() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        var rows = try #require(desk.read()["rows"] as? [String: [Int]])
        rows["1/1"] = [7, 5]
        rows["1/2"] = [20, 21, 8, 9]
        try desk.set(["rows": rows])
        let run = try desk.run("restore")
        #expect(run.status == 0, "\(run.stdout)")
        #expect(run.stdout.contains("Space 1: its windows changed"))
    }

    @Test("a KiwiDesk that only just opened is asked again")
    func recordWaitsForTheStart() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        try desk.set(["starting": 1])
        #expect(try desk.run("record", pace: "1").status == 0)
        #expect(isOwed(desk))
    }

    /// A lone window may fill the screen, so its width says nothing.
    @Test("a Space that had or has one window is left alone")
    func loneWindowIsLeft() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        try desk.set(["closed": [21]])
        let run = try desk.run("restore")
        #expect(run.status == 0, "\(run.stdout)")
        #expect(run.stdout.contains("Space 2: its windows changed"))
        #expect(try desk.slots()["1/2"] == 1439)

        let lone = try relaunched(["closed": [21]])
        defer { lone.remove() }
        try lone.set(["closed": [Int]()])
        #expect(try lone.run("restore").status == 0)
        #expect(try lone.slots()["1/2"] == 1439)
    }

    /// The sizes still owed are the only copy until then.
    @Test("a KiwiDesk that does not answer leaves the last record")
    func failedRecordKeepsTheLast() throws {
        let desk = try relaunched()
        defer { desk.remove() }
        let before = try Data(contentsOf: desk.file)
        try FileManager.default.removeItem(
            at: desk.root.appendingPathComponent("KiwiDesk.app/Contents")
        )
        #expect(try desk.run("record").status != 0)
        #expect(try Data(contentsOf: desk.file) == before)
    }
}
