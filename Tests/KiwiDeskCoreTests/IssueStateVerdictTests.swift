import Foundation
import Testing

/// Which release `scripts/issue-release-state` says has a fix, and
/// which one it expects to (#4310). Every issue starts without the
/// label unless the case says so.
@Suite("scripts/issue-release-state tells released from pending")
struct IssueStateVerdictTests {
    private func writes(
        _ setUp: (IssueStateDesk) throws -> Void
    ) throws -> (writes: [String], told: String) {
        let desk = try IssueStateDesk()
        defer { desk.remove() }
        try setUp(desk)
        let run = try desk.run("--apply")
        #expect(run.status == 0, "\(run.stderr)")
        return (desk.writes, run.stdout)
    }

    @Test("a draft or a prerelease has released nothing")
    func unpublishedIsPending() throws {
        for prerelease in [true, false] {
            let run = try writes { desk in
                let fix = try desk.land("fix")
                try desk.tag("v7.0.0")
                try desk.publish(
                    "v7.0.0",
                    draft: !prerelease,
                    prerelease: prerelease
                )
                try desk.close(1, by: .pull(fix), milestone: "7.0.0")
            }
            #expect(run.writes == ["1 on"], "prerelease \(prerelease)")
        }
    }

    /// Between the tag and the publication the shipped milestone is
    /// already closed, so the lowest open one is a release too late.
    @Test("a fix in an unpublished tag gets that tag's milestone")
    func taggedMilestone() throws {
        let run = try writes { desk in
            let fix = try desk.land("fix")
            try desk.tag("v7.0.0")
            let late = try desk.land("late")
            try desk.setMilestones([
                ["number": 61, "title": "7.0.0", "state": "closed"],
                ["number": 70, "title": "7.1.0", "state": "open"],
            ])
            try desk.close(1, by: .pull(fix))
            try desk.close(2, by: .pull(late))
        }
        #expect(
            run.writes == [
                "1 milestone 7.0.0", "1 on", "2 milestone 7.1.0", "2 on",
            ]
        )
    }

    @Test("no open milestone leaves a warning, and the label")
    func noMilestoneOpen() throws {
        let run = try writes { desk in
            try desk.setMilestones([])
            try desk.close(1, by: .pull(try desk.land("fix")))
        }
        #expect(run.writes == ["1 on"])
        #expect(run.told.contains("warning: #1: no milestone"))
    }

    @Test("the commit outvotes the milestone, and says so")
    func commitOutvotesMilestone() throws {
        let run = try writes { desk in
            let fix = try desk.land("fix")
            try desk.tag("v7.0.0")
            try desk.publish("v7.0.0")
            let next = try desk.land("next")
            try desk.close(
                1,
                by: .pull(fix),
                author: "someone",
                milestone: "8.0.0",
                labelled: true
            )
            // Planned for 7.0.0, landed after it was tagged.
            try desk.close(2, by: .pull(next), milestone: "7.0.0")
        }
        #expect(
            run.writes == ["1 comment Released in 7.0.0", "1 off", "2 on"]
        )
        #expect(run.told.contains("#1: released in 7.0.0, but"))
        #expect(run.told.contains("#2: in no release, yet"))
    }

    /// `latest` by number: 7.10.0 is newer than 7.9.0.
    @Test("versions compare as numbers")
    func numericVersions() throws {
        let run = try writes { desk in
            let fix = try desk.land("fix")
            for tag in ["v7.10.0", "v7.9.0"] {
                try desk.tag(tag)
                try desk.publish(tag)
            }
            try desk.close(
                1,
                by: .pull(fix),
                author: "someone",
                labelled: true
            )
        }
        #expect(
            run.writes == ["1 comment Released in 7.9.0", "1 off"]
        )
    }

    @Test("what is no fix loses the label and gets no comment")
    func noFix() throws {
        let run = try writes { desk in
            let fix = try desk.land("fix")
            for (number, state, reason) in [
                (1, "OPEN", "REOPENED"), (2, "CLOSED", "NOT_PLANNED"),
                (3, "CLOSED", "DUPLICATE"),
            ] {
                try desk.close(
                    number,
                    by: .pull(fix),
                    author: "someone",
                    milestone: "7.0.0",
                    labelled: true,
                    reason: reason,
                    state: state
                )
            }
            try desk.close(4, by: .pull(fix), reason: "NOT_PLANNED")
        }
        #expect(run.writes == ["1 off", "2 off", "3 off"])
    }

    /// A reporter may close their own issue as completed, and an
    /// answered question is no fix.
    @Test("a close by hand counts from the owner, with a milestone")
    func closedByHand() throws {
        let run = try writes { desk in
            try desk.close(1, by: .hand("hajiboy95"), milestone: "7.0.0")
            try desk.close(2, by: .hand("someone"), milestone: "7.0.0")
            try desk.close(3, by: .hand("hajiboy95"))
            try desk.close(4, by: .hand(nil), milestone: "7.0.0")
            try desk.close(5, by: .hand("hajiboy95"), milestone: "Some day")
        }
        #expect(run.writes == ["1 on"])
    }

    /// 6.9.0 was planned and folded away, so it never ships itself.
    @Test("a hand close ships with the first release from its milestone")
    func foldedMilestone() throws {
        let run = try writes { desk in
            try desk.tag("v7.0.0")
            try desk.publish("v7.0.0")
            try desk.close(
                1,
                by: .hand("hajiboy95"),
                author: "someone",
                milestone: "6.9.0",
                labelled: true,
                closedAt: "1970-01-01T00:00:01Z"
            )
        }
        #expect(
            run.writes == ["1 comment Released in 7.0.0", "1 off"]
        )
    }

    /// Reopened after 7.0.0 and closed again by hand, an issue still
    /// names 7.0.0, which does not have the second fix.
    @Test("a hand close after the tag warns and tells nobody")
    func lateHandClose() throws {
        let run = try writes { desk in
            try desk.tag("v7.0.0")
            try desk.publish("v7.0.0")
            try desk.close(
                1,
                by: .hand("hajiboy95"),
                author: "someone",
                milestone: "7.0.0",
                labelled: true
            )
        }
        #expect(run.writes == ["1 off"])
        #expect(run.told.contains("#1: closed by hand after 7.0.0"))
        #expect(run.told.contains("tell an outside reporter"))
    }

    @Test("a reopened issue is judged by its last fix")
    func lastCloseCounts() throws {
        let run = try writes { desk in
            let first = try desk.land("first")
            try desk.tag("v7.0.0")
            try desk.publish("v7.0.0")
            let second = try desk.land("second")
            for fix in [first, second] {
                try desk.close(
                    1,
                    by: .pull(fix),
                    author: "someone",
                    milestone: "8.0.0",
                    labelled: true
                )
            }
        }
        #expect(run.writes == [])
    }

    /// Their commit names nothing here, so each counts as a close by
    /// hand; these have no milestone and earn nothing.
    @Test("a closer elsewhere is no commit of this main")
    func foreignCloser() throws {
        let run = try writes { desk in
            let fix = try desk.land("fix")
            try desk.close(1, by: .commit(fix, repository: "o/fork"))
            try desk.close(2, by: .pull(fix, base: "release/7.0.0"))
        }
        #expect(run.writes == [])
    }

    /// A late comment on an old issue brings it up again. The base
    /// commit, tagged at second 1000, is where the window starts.
    @Test("an issue closed before the latest tag is left alone")
    func historyIsLeftAlone() throws {
        let run = try writes { desk in
            try desk.close(
                1,
                by: .hand("hajiboy95"),
                milestone: "7.0.0",
                closedAt: "1970-01-01T00:16:39Z"
            )
            try desk.close(
                2,
                by: .hand("hajiboy95"),
                milestone: "7.0.0",
                closedAt: "1970-01-01T00:16:40Z"
            )
            // Released, but never labelled.
            try desk.close(
                3,
                by: .hand("hajiboy95"),
                author: "someone",
                milestone: "6.4.0"
            )
        }
        #expect(run.writes == ["2 on"])
    }
}
