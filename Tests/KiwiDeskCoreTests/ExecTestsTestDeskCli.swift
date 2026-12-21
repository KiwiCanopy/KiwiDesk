import Foundation
import Testing

/// `scripts/test-desk cli` drives the KiwiDesk running on the test
/// desk, a bundle swapped in mid-run too (#4173), on
/// `TestDeskStub`'s stub bundles: each runs `cat`, so the CLI's
/// output is the file it is handed. Serialized: the script's
/// pointer file is one per `$TMPDIR`.
@Suite("test-desk cli drives the KiwiDesk on the desk", .serialized)
struct ExecTestsTestDeskCli {
    /// A swap that removed the folder `up` opened leaves only the
    /// running bundle to answer.
    @Test("a bundle swapped in mid-run answers the CLI")
    func swappedBundleAnswers() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let pid = try desk.launch("swapped", home: desk.deskRoot)
        let alive = try desk.runs(pid)
        try #require(alive)
        try FileManager.default.removeItem(at: desk.bundle("mine"))
        let run = try desk.cli([try note(desk)])
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout == Self.text, "\(run.stdout)")
    }

    /// With nothing on the desk's root, the bundle `up` opened runs,
    /// and a KiwiDesk on another home is never taken for it.
    @Test("with nothing on the desk, the bundle up opened answers")
    func recordedBundleAnswers() throws {
        let desk = try TestDeskStub()
        defer { desk.remove() }
        let pid = try desk.launch("other", home: desk.deskRoot + "-other")
        let alive = try desk.runs(pid)
        try #require(alive)
        let run = try desk.cli([try note(desk)])
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout == Self.text, "\(run.stdout)")
        try FileManager.default.removeItem(at: desk.bundle("mine"))
        let gone = try desk.cli([try note(desk)])
        #expect(gone.status != 0, "another home's KiwiDesk answered")
    }

    private static let text = "test desk note\n"

    /// A file whose contents a stub's `cat` prints.
    private func note(_ desk: TestDeskStub) throws -> String {
        let file = desk.root.appendingPathComponent("note.txt")
        try Data(Self.text.utf8).write(to: file)
        return file.path
    }
}
