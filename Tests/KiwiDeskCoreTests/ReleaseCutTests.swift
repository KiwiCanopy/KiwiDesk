import Foundation
import Testing

/// `scripts/release.sh`, run whole on a scratch repository: what
/// each phase runs, records and pushes for each answer CI gives
/// (#4101). `CiPassedTests` holds the answers themselves.
@Suite("release.sh cuts on CI's word")
struct ReleaseCutTests {
    private typealias Desk = ReleaseCutDesk

    private static let light = ["swift build", "lint"]
    private static let full = [
        "swift build", "swift test -q", "lint", "swift build -c release",
    ]

    /// A desk whose `main` CI answered with `suite`.
    private func desk(suite: String) throws -> Desk {
        let desk = try Desk()
        let sha = try desk.git(["rev-parse", "HEAD"])
        try desk.answer(sha, [.init(jobs: Desk.jobs(suite: suite))])
        return desk
    }

    /// Lands phase A's branch on `main` as a squash merge does.
    private func mergeStamp(_ desk: Desk) throws {
        try desk.git(["checkout", "-q", "main"])
        try desk.git(["merge", "-q", "--squash", "chore/stamp-99.0.0"])
        try desk.git(["commit", "-q", "-m", "stamp (#1)"])
        try desk.git(["push", "-q", "origin", "main"])
    }

    private func remoteRefs(_ desk: Desk) throws -> String {
        try desk.git(["ls-remote", "origin"])
    }

    @Test("a CI pass leaves the build and the lint, and is recorded")
    func passRunsTheShortGate() throws {
        let desk = try desk(suite: "success")
        defer { desk.remove() }
        let run = try desk.cut()
        try #require(run.status == 0, "\(run.stderr)")
        #expect(desk.steps == Self.light)
        let tree = try desk.git(["rev-parse", "chore/stamp-99.0.0^{tree}"])
        #expect(desk.record == tree)
        #expect(try remoteRefs(desk).contains("chore/stamp-99.0.0"))
    }

    /// Nothing recorded, pushed or left stamped in the tree.
    private func expectNothingBehind(_ desk: Desk) throws {
        #expect(desk.record == nil)
        #expect(try desk.git(["status", "--porcelain"]).isEmpty)
        #expect(try !remoteRefs(desk).contains("stamp"))
    }

    @Test("a CI red stops the cut and leaves nothing behind")
    func redStopsTheCut() throws {
        let desk = try desk(suite: "failure")
        defer { desk.remove() }
        let run = try desk.cut()
        #expect(run.status == 1, "\(run.stdout)")
        #expect(run.stderr.contains("gh run rerun"), "\(run.stderr)")
        #expect(desk.steps.isEmpty)
        try expectNothingBehind(desk)
    }

    @Test(
        "a failing local step stops the cut on either gate",
        arguments: [
            ("swift build", true), ("lint", true), ("swift build", false),
            ("swift test -q", false), ("lint", false),
            ("swift build -c release", false),
        ]
    )
    func failingStepStopsTheCut(
        _ step: String,
        _ answered: Bool
    ) throws {
        let desk = try desk(suite: "success")
        defer { desk.remove() }
        if !answered { try desk.takeGitHubDown() }
        try desk.fail(step)
        let run = try desk.cut()
        #expect(run.status != 0, "\(run.stdout)")
        #expect(desk.steps.last == step)
        try expectNothingBehind(desk)
    }

    @Test("GitHub not answering runs the whole gate")
    func downRunsTheFullGate() throws {
        let desk = try desk(suite: "success")
        defer { desk.remove() }
        try desk.takeGitHubDown()
        let run = try desk.cut()
        try #require(run.status == 0, "\(run.stderr)")
        #expect(desk.steps == Self.full)
        #expect(desk.record != nil)
    }

    @Test("--skip-verify records nothing")
    func skipRecordsNothing() throws {
        let desk = try desk(suite: "failure")
        defer { desk.remove() }
        let run = try desk.cut(["--skip-verify"])
        try #require(run.status == 0, "\(run.stderr)")
        #expect(desk.steps.isEmpty)
        #expect(desk.record == nil)
    }

    /// The merged stamp has no CI answer here, so a phase B that
    /// asked would refuse.
    @Test("phase B tags the recorded tree without asking again")
    func recordedTreeIsTagged() throws {
        let desk = try desk(suite: "success")
        defer { desk.remove() }
        try #require(try desk.cut().status == 0)
        try mergeStamp(desk)
        let run = try desk.cut()
        try #require(run.status == 0, "\(run.stderr)")
        #expect(desk.steps.isEmpty)
        #expect(try remoteRefs(desk).contains("refs/tags/v99.0.0"))
    }

    @Test(
        "phase B asks about a tree it did not record",
        arguments: ["success", "failure"]
    )
    func otherTreeIsAskedAbout(_ suite: String) throws {
        let desk = try desk(suite: "success")
        defer { desk.remove() }
        try #require(try desk.cut().status == 0)
        try mergeStamp(desk)
        let sha = try desk.land("late")
        try desk.answer(sha, [.init(jobs: Desk.jobs(suite: suite))])
        let run = try desk.cut()
        let passes = suite == "success"
        #expect((run.status == 0) == passes, "\(run.stderr)")
        #expect(desk.steps == (passes ? Self.light : []))
        #expect(
            try remoteRefs(desk).contains("refs/tags/v99.0.0") == passes
        )
    }
}
