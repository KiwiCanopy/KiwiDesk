import Foundation
import Testing

/// `scripts/test-desk down` stops whatever runs on the test desk and
/// checks the owner's KiwiDesk is back (#4029), on `TestDeskStub`'s
/// stub bundles. Serialized: the script's pointer file is one per
/// `$TMPDIR`.
@Suite("test-desk down brings the owner's KiwiDesk back", .serialized)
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
            let alive = try runs(pid)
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
    /// (the owner's KiwiDesk has the same one) or a root it begins,
    /// spaces included.
    @Test("a KiwiDesk on another home is left running")
    func otherHomeIsLeft() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let others = [
            try desk.launch("other", home: desk.deskRoot + "-other"),
            try desk.launch("other", home: desk.deskRoot + " x"),
        ]
        for pid in others {
            let alive = try runs(pid)
            try #require(alive)
        }
        let run = try desk.down()
        #expect(run.status == 0, "\(run.stderr)")
        for pid in others {
            #expect(kill(pid, 0) == 0, "down stopped another KiwiDesk")
        }
    }

    /// A stub is in the process table under its bundle's name.
    private func runs(_ pid: pid_t) throws -> Bool {
        try pollBlocking {
            let run = try spawn(
                "/bin/ps",
                ["-o", "command=", "-p", "\(pid)"]
            )
            return run.stdout.contains("KiwiDesk.app/Contents/MacOS")
        }
    }

    /// A stopped process takes a moment to be reaped.
    private func ends(_ pid: pid_t) -> Bool {
        pollBlocking { kill(pid, 0) != 0 }
    }
}
