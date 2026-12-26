import Foundation
import Testing

/// `scripts/issue-release-state` (#4310), run whole on
/// `IssueStateDesk`. The failures that matter are public: a comment
/// posted twice, one naming the wrong release, and a label lost
/// before its comment went out.
@Suite("scripts/issue-release-state labels, comments and stops")
struct IssueStateScriptTests {
    private func desk(
        _ body: (IssueStateDesk) throws -> Void
    ) throws {
        let desk = try IssueStateDesk()
        defer { desk.remove() }
        try body(desk)
    }

    /// Applies, and returns what was written.
    private func apply(_ desk: IssueStateDesk) throws -> [String] {
        let run = try desk.run("--apply")
        #expect(run.status == 0, "\(run.stderr)")
        return desk.writes
    }

    @Test("a landed fix gets the label, and a milestone if it has none")
    func landed() throws {
        try desk { desk in
            let fix = try desk.land("fix")
            try desk.close(1, by: .pull(fix))
            try desk.close(2, by: .commit(fix), milestone: "8.0.0")
            #expect(
                try apply(desk) == ["1 milestone 7.0.0", "1 on", "2 on"]
            )
            #expect(try apply(desk) == [])
        }
    }

    @Test("a dry run names the changes and writes nothing")
    func dryRun() throws {
        try desk { desk in
            try desk.close(1, by: .pull(try desk.land("fix")))
            let run = try desk.run()
            #expect(run.status == 0, "\(run.stderr)")
            #expect(
                run.stdout.contains("#1 would: milestone 7.0.0, label on")
            )
            #expect(desk.writes == [])
        }
    }

    @Test("--issue looks at that one alone")
    func oneIssue() throws {
        try desk { desk in
            let fix = try desk.land("fix")
            try desk.close(1, by: .pull(fix), milestone: "7.0.0")
            try desk.close(2, by: .pull(fix), milestone: "7.0.0")
            #expect(try desk.run("--apply", "--issue", "2").status == 0)
            #expect(desk.writes == ["2 on"])
        }
    }

    @Test("a release takes the label off and tells an outside reporter")
    func released() throws {
        try desk { desk in
            let fix = try desk.land("fix")
            try desk.tag("v7.0.0")
            try desk.publish("v7.0.0")
            for (number, author) in [
                (1, "hajiboy95"), (2, "someone"), (3, nil), (4, "robot"),
            ] {
                try desk.close(
                    number,
                    by: .pull(fix),
                    author: author,
                    bot: author == "robot",
                    milestone: "7.0.0",
                    labelled: true
                )
            }
            #expect(
                try apply(desk) == [
                    "1 off", "2 comment Released in 7.0.0", "2 off",
                    "3 off", "4 off",
                ]
            )
            #expect(try apply(desk) == [])
        }
    }

    /// The second release came out before the first run was repeated:
    /// the comment still names the one that brought the fix.
    @Test("a run that died after the comment does not post it again")
    func stoppedHalfwayCommentsOnce() throws {
        try desk { desk in
            let fix = try desk.land("fix")
            try desk.tag("v7.0.0")
            try desk.publish("v7.0.0")
            for number in [1, 2] {
                try desk.close(
                    number,
                    by: .pull(fix),
                    author: "someone",
                    milestone: "7.0.0",
                    labelled: true
                )
            }
            let run = try desk.run("--apply", down: "1 off")
            #expect(run.status == 1)
            #expect(run.stderr.contains("#1 failed"))
            // One failure does not cost the next issue its turn.
            #expect(
                desk.writes == [
                    "1 comment Released in 7.0.0",
                    "2 comment Released in 7.0.0", "2 off",
                ]
            )
            try desk.land("later")
            try desk.tag("v7.1.0")
            try desk.publish("v7.1.0")
            #expect(try apply(desk) == ["1 off"])
        }
    }

    @Test("a failed comment keeps the label, so the next run owes it")
    func failedCommentKeepsLabel() throws {
        try desk { desk in
            let fix = try desk.land("fix")
            try desk.tag("v7.0.0")
            try desk.publish("v7.0.0")
            try desk.close(
                1,
                by: .pull(fix),
                author: "someone",
                milestone: "7.0.0",
                labelled: true
            )
            #expect(try desk.run("--apply", down: "1 comment").status == 1)
            #expect(desk.writes == [])
            #expect(
                try apply(desk) == ["1 comment Released in 7.0.0", "1 off"]
            )
        }
    }

    @Test("a comment already there, on any page, is enough")
    func commentAlreadyThere() throws {
        try desk { desk in
            let fix = try desk.land("fix")
            try desk.tag("v7.0.0")
            try desk.publish("v7.0.0")
            try desk.close(
                1,
                by: .pull(fix),
                author: "someone",
                milestone: "7.0.0",
                labelled: true
            )
            try desk.comment(1, "Released in 7.0.0")
            #expect(try apply(desk) == ["1 off"])
        }
    }

    @Test("a label taken off in between is no failure")
    func labelAlreadyGone() throws {
        try desk { desk in
            try desk.close(
                1,
                by: .hand("hajiboy95"),
                labelled: true,
                state: "OPEN"
            )
            #expect(try desk.run("--apply", down: "gone").status == 0)
        }
    }

    @Test("without the label it refuses before any write")
    func missingLabel() throws {
        try desk { desk in
            try desk.close(1, by: .pull(try desk.land("fix")))
            try desk.dropLabel()
            let run = try desk.run("--apply")
            #expect(run.status == 1)
            #expect(run.stderr.contains("fixed-on-main does not exist"))
            #expect(desk.writes == [])
            #expect(try desk.run().status == 0)
        }
    }

    @Test("an expected release that is not published stops the run")
    func expectedRelease() throws {
        try desk { desk in
            try desk.close(1, by: .pull(try desk.land("fix")))
            try desk.publish("v7.0.0", draft: true)
            let run = try desk.run("--apply", "--expect-release", "v7.0.0")
            #expect(run.status == 1)
            #expect(desk.writes == [])
            let known = try desk.run("--expect-release", "v6.4.0")
            #expect(known.status == 0, "\(known.stderr)")
        }
    }

    /// Answering from what the clone lacks would call a released fix
    /// unreleased.
    @Test("a clone without a release's tag or commit is refused")
    func incompleteClone() throws {
        try desk { desk in
            let gone = String(repeating: "a", count: 40)
            try desk.close(1, by: .commit(gone), milestone: "7.0.0")
            let unknown = try desk.run("--apply")
            #expect(unknown.status == 1)
            #expect(unknown.stderr.contains("#1 failed: git failed"))
            #expect(desk.writes == [])
            try desk.publish("v7.0.0")
            let run = try desk.run("--apply")
            #expect(run.status == 1)
            #expect(run.stderr.contains("lacks the tags v7.0.0"))
        }
    }

    @Test("a shallow clone is refused")
    func shallowClone() throws {
        try desk { desk in
            try desk.close(1, by: .pull(try desk.land("fix")))
            try desk.makeShallow()
            let run = try desk.run("--apply")
            #expect(run.status == 1)
            #expect(run.stderr.contains("this clone is shallow"))
            #expect(desk.writes == [])
        }
    }
}
