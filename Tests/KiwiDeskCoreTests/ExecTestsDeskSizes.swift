import Foundation
import Testing

/// `scripts/desk-sizes` carries the sizes a user set by hand in their
/// Scrolling Spaces over the quit `scripts/test-desk` needs, on
/// `DeskSizesStub`'s made-up desk.
@Suite("desk-sizes gives the owner's sizes back")
struct ExecTestsDeskSizes {
    /// One resize a Space: a second window's would shrink the size
    /// they share again.
    @Test("each Space on each Desktop gets its size from one resize")
    func givesBack() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        let before = try desk.slots()
        let recorded = try desk.run("record")
        #expect(recorded.status == 0, "\(recorded.stdout)")
        try desk.relaunch()
        let run = try desk.run("restore")
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        var want = before
        want["2/3"] = 1439  // BSP: not a shared size
        #expect(try desk.slots() == want)
        let calls = try desk.calls()
        #expect(calls.filter { $0.hasPrefix("resize") }.count == 3)
        // Back where it started.
        let now = try desk.read()
        #expect(now["desktop"] as? Int == 1)
        #expect(now["active"] as? String == "1")
        #expect(!FileManager.default.fileExists(atPath: desk.file.path))
    }

    /// Window 8's app keeps it at 800, so its width is not the Space's.
    @Test("the size most windows share is the one given back")
    func sharedSizeWins() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        try desk.set(["closed": [7]])
        _ = try desk.run("record")
        try desk.relaunch()
        _ = try desk.run("restore")
        #expect(try desk.slots()["1/1"] == 748)
    }

    @Test("sizes that did not change send no resize")
    func unchangedIsLeft() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        _ = try desk.run("record")
        let run = try desk.run("restore")
        #expect(run.status == 0, "\(run.stdout)")
        #expect(try desk.calls().allSatisfy { !$0.hasPrefix("resize") })
    }

    @Test("input by somebody else stops it and keeps the record")
    func standsDown() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        _ = try desk.run("record")
        try desk.relaunch()
        try desk.set(["idle": -1])
        let run = try desk.run("restore")
        #expect(run.status != 0)
        #expect(run.stdout.contains("somebody is at the Mac"))
        #expect(try desk.calls().isEmpty)
        try desk.set(["idle": 9999])
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/1"] == 748)
    }

    /// KiwiDesk 6.4.0 leaves Control held after `focus_desktop`
    /// (#4522); a Shift held before it is somebody's own.
    @Test("a Control left held is let go, a key held before is not")
    func letsGoOfControl() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        _ = try desk.run("record")
        try desk.relaunch()
        try desk.set(["sticks": true, "held": [56]])
        _ = try desk.run("restore")
        #expect(try desk.calls().contains("focus_desktop 2"))
        #expect(try desk.read()["held"] as? [Int] == [56])
    }

    @Test("a refused resize is tried once a Space and stays owed")
    func refusalStaysOwed() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        _ = try desk.run("record")
        try desk.relaunch()
        try desk.set(["refuses": true])
        let run = try desk.run("restore")
        #expect(run.status != 0)
        #expect(run.stdout.contains("did not come back"), "\(run.stdout)")
        let calls = try desk.calls()
        #expect(calls.filter { $0.hasPrefix("resize") }.count == 3)
        #expect(try desk.read()["desktop"] as? Int == 1)
        #expect(FileManager.default.fileExists(atPath: desk.file.path))
    }

    /// A lone window may fill the screen, so its width says nothing.
    @Test("a Space down to one window is left alone")
    func loneWindowIsLeft() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        _ = try desk.run("record")
        try desk.relaunch()
        try desk.set(["closed": [21]])
        let run = try desk.run("restore")
        #expect(run.status == 0, "\(run.stdout)")
        #expect(run.stdout.contains("Space 2: its windows changed"))
        #expect(try desk.slots()["1/2"] == 1439)
    }
}
