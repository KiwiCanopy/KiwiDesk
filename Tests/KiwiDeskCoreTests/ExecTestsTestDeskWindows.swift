import Foundation
import Testing

/// `scripts/test-desk windows` opens only the desk's own subject and
/// counts its windows by the desk's state; `down` stops only the
/// subjects started from the desk's root (#4203). On `TestDeskStub`:
/// a stub subject reports window numbers it never drew, and `mine`'s
/// CLI answers `get_state` with the windows the test names.
@Suite("test-desk windows opens the desk's own subject")
struct ExecTestsTestDeskWindows {
    private func desk(reporting ids: [Int]?) throws -> TestDeskStub {
        let desk = try TestDeskStub()
        try desk.subject(
            at: URL(fileURLWithPath: desk.deskRoot),
            reporting: ids
        )
        return desk
    }

    @Test("every reported window the desk tracks is recorded")
    func trackedWindowsRecorded() throws {
        let desk = try desk(reporting: [101, 102])
        defer { desk.remove() }
        try desk.tracks("mine", [7, 101, 102])
        let run = try desk.windows(2)
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout.contains("opened 2 subject windows"))
        let state = try String(
            contentsOfFile: desk.deskRoot + "/state",
            encoding: .utf8
        )
        #expect(state.contains("subject.window=101\n"), "\(state)")
        #expect(state.contains("subject.window=102\n"), "\(state)")
    }

    /// A window the subject reports but the desk never adopted fails
    /// the run by name: an app's own word is not the evidence.
    @Test("a reported window the desk lacks fails by name")
    func untrackedWindowNamed() throws {
        let desk = try desk(reporting: [101, 102])
        defer { desk.remove() }
        try desk.tracks("mine", [101])
        let run = try desk.windows(2)
        #expect(run.status != 0)
        #expect(
            run.stderr.contains("tracks no window 102"),
            "\(run.stderr)"
        )
    }

    /// The #4203 failure: `windows` dies before recording anything,
    /// and `down` still stops the subject, by its path.
    @Test("a subject that reports nothing fails and is still stopped")
    func silentSubjectStopped() throws {
        let desk = try desk(reporting: nil)
        defer { desk.remove() }
        let run = try desk.windows(1)
        #expect(run.status != 0)
        #expect(run.stderr.contains("reported no window"), "\(run.stderr)")
        let started = try #require(desk.opened.last)
        #expect(kill(started, 0) == 0)
        let down = try desk.down()
        #expect(down.status == 0, "\(down.stderr)")
        let stopped = pollBlocking { kill(started, 0) != 0 }
        #expect(stopped, "the subject still runs")
    }

    /// Stopping by the whole root: a subject from a root the desk's
    /// begins, or anywhere else, is not the desk's. Both stubs are held
    /// before their `exec`, so a launch that returns early fails here
    /// every time, not only under load (#4247).
    @Test("a subject from another root is left running")
    func otherRootIsLeft() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let own = try desk.subject(
            at: URL(fileURLWithPath: desk.deskRoot),
            reporting: [101],
            hold: 2
        )
        let other = try desk.subject(
            at: URL(fileURLWithPath: desk.deskRoot + "-other"),
            reporting: [9],
            hold: 2
        )
        let pid = try desk.launchSubject(other)
        let ours = try desk.launchSubject(own)
        let down = try desk.down()
        #expect(down.status == 0, "\(down.stderr)")
        let stopped = pollBlocking { kill(ours, 0) != 0 }
        #expect(stopped, "the desk's own subject still runs")
        #expect(kill(pid, 0) == 0, "down stopped another root's subject")
    }
}
