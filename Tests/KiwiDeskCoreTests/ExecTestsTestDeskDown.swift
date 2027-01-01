import Foundation
import Testing

/// `scripts/test-desk down` stops whatever runs on the test desk and
/// checks the owner's KiwiDesk is back (#4029), on `TestDeskStub`'s
/// stub bundles.
@Suite("test-desk down brings the owner's KiwiDesk back")
struct ExecTestsTestDeskDown {
    /// A rebuilt bundle swapped in mid-run is not the one `up` named,
    /// and would keep the owner's from opening. `up` records the
    /// root resolved; a person typing the swap writes it unresolved.
    @Test("a bundle swapped in mid-run is stopped too")
    func swappedBundleIsStopped() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let home = desk.deskRoot
        try #require(home.hasPrefix("/private/"))
        let swapped = [
            try desk.launch("swapped", home: home),
            try desk.launch("swapped", home: String(home.dropFirst(8))),
        ]
        for pid in swapped {
            let alive = try desk.runs(pid)
            try #require(alive)
        }
        let run = try desk.down()
        #expect(run.status == 0, "\(run.stderr)")
        for pid in swapped {
            #expect(ends(pid), "the swapped bundle still runs")
        }
        let owner = try #require(desk.opened.last)
        #expect(kill(owner, 0) == 0)
        #expect(
            run.stdout.contains("running: \(desk.bundle("prev").path)"),
            "\(run.stdout)"
        )
    }

    /// Left running, the desk's instance would tile the owner's
    /// windows. One on another home stays, though it runs the same bundle.
    @Test("an instance that does not quit is ended before the reopen")
    func heldQuitIsEnded() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let held = try ["mine", "swapped"].map {
            try desk.launch($0, home: desk.deskRoot, holdsQuit: true)
        }
        let other = try desk.launch(
            "mine",
            home: desk.deskRoot + "-other",
            holdsQuit: true
        )
        for pid in held + [other] {
            let alive = try desk.runs(pid)
            try #require(alive)
        }
        let run = try desk.down()
        #expect(run.status == 0, "\(run.stderr)")
        for pid in held {
            #expect(ends(pid), "the held instance still runs")
            #expect(run.stdout.contains("\(pid) did not quit"))
        }
        #expect(kill(other, 0) == 0, "down ended another KiwiDesk")
        #expect(desk.runningAtLastOpen == [other])
        let owner = try #require(desk.opened.last)
        #expect(owner != other)
        #expect(kill(owner, 0) == 0)
    }

    /// `open` returns 0 beside a running instance and starts nothing,
    /// and a second instance quits on the machine-wide lock: neither
    /// is the owner's KiwiDesk back.
    @Test(
        "an owner's KiwiDesk that does not stay up fails the run",
        arguments: ["none", "brief"]
    )
    func missingOwnerFails(open: String) throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let run = try desk.down(open: open)
        #expect(run.status != 0)
        #expect(!run.stdout.contains("running:"), "\(run.stdout)")
        #expect(run.stderr.contains("by hand"), "\(run.stderr)")
    }

    /// `pgrep` lists by pid, so the other one comes last. Taken for the
    /// answer, it kept `down` settling fifty times over, a minute.
    @Test("the owner's KiwiDesk is back at once beside another one")
    func settlesOnce() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let run = try desk.down(open: "beside")
        #expect(run.status == 0, "\(run.stderr)")
        #expect(desk.opened.count == 2)
        #expect(desk.settles == 1)
    }

    /// An exported KIWIDESK_HOME would reopen the owner's KiwiDesk
    /// on the test desk it just deleted.
    @Test("the owner's KiwiDesk reopens without the desk's home")
    func ownerOpensOnItsOwnHome() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let run = try desk.down(exported: desk.deskRoot)
        #expect(run.status == 0, "\(run.stderr)")
        #expect(desk.openHomes == [""], "\(desk.openHomes)")
    }

    /// Stopping by the desk's whole root, never by the bundle's name
    /// (the owner's KiwiDesk has the same one), the bundle `up` opened
    /// (the owner's may be that one) or a root it begins, spaces
    /// included.
    @Test("a KiwiDesk on another home is left running")
    func otherHomeIsLeft() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let others = [
            try desk.launch("other", home: desk.deskRoot + "-other"),
            try desk.launch("other", home: desk.deskRoot + " x"),
            try desk.launch("mine", home: desk.deskRoot + "-other"),
        ]
        for pid in others {
            let alive = try desk.runs(pid)
            try #require(alive)
        }
        let run = try desk.down()
        #expect(run.status == 0, "\(run.stderr)")
        for pid in others {
            #expect(kill(pid, 0) == 0, "down stopped another KiwiDesk")
        }
    }

    /// A stopped process takes a moment to be reaped.
    private func ends(_ pid: pid_t) -> Bool {
        pollBlocking { kill(pid, 0) != 0 }
    }
}
