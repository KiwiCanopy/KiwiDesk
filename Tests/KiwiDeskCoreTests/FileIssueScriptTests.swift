import Foundation
import Testing

/// `scripts/file-issue` (#4024), run whole on `FileIssueDesk`'s
/// fake `gh`. Two failures matter most: an issue left without what
/// was asked while the script said it was filed, and a rerun that
/// files the same issue twice.
@Suite("scripts/file-issue sets and reads back the triage")
struct FileIssueScriptTests {
    private static let triage = [
        "--type", "Bug", "--priority", "High", "--effort", "Low",
    ]
    private static let filing = ["create", "patch", "fields", "read"]

    private func new(_ desk: FileIssueDesk) -> [String] {
        ["--title", "🐛 It's broken", "--body-file", desk.body.path]
    }

    @Test(
        "a filing sets all four and prints the number",
        arguments: ["6.5.0", "69"]
    )
    func filesAndReadsBack(_ milestone: String) throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        let run = try desk.file(
            new(desk) + Self.triage + ["--milestone", milestone]
        )
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout == "7\n")
        // Said at once, for a run killed before its end.
        #expect(run.stderr == "file-issue: created issue 7\n")
        #expect(
            desk.issue == [
                "title": "🐛 It's broken", "body": "What happened\n",
                "type": "Bug", "milestone": "69", "PR": "High",
                "EF": "Low",
            ]
        )
        #expect(desk.calls == ["discover", "milestones"] + Self.filing)
        // Called from elsewhere, it still files here.
        // Foundation resolves a path under /tmp unlike `realpath`.
        func plain(_ path: String) -> String {
            URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        }
        #expect(
            Set(desk.repositories.map(plain))
                == [plain(scriptFixtureRepoRoot().path)]
        )
    }

    @Test("a collector without a milestone asks for neither")
    func collectorTakesNoFields() throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        let run = try desk.file(
            new(desk) + ["--type", "Task", "--no-fields", "--no-milestone"]
        )
        #expect(run.status == 0, "\(run.stderr)")
        #expect(desk.calls == ["create", "patch", "read"])
        #expect(desk.issue["PR"] == nil)
        #expect(desk.issue["milestone"] == "None")
    }

    /// The exit code is the whole point of the read-back.
    @Test(
        "a value that did not land is an error naming the issue",
        arguments: [
            ("type-dropped", "type is None, not Bug"),
            ("milestone-dropped", "milestone is None, not 69"),
            ("PR-dropped", "priority is None, not High"),
            ("EF-dropped", "effort is None, not Low"),
            ("refused", "the fields were refused"),
            ("patch-down", "HTTP 502"), ("fields-down", "HTTP 502"),
            ("read-down", "HTTP 502"), ("patch-html", "unreadable answer"),
            ("read-list", "has no attribute"),
        ]
    )
    func unlandedValueFails(_ fault: String, _ told: String) throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        let triage = Self.triage + ["--milestone", "6.5.0"]
        let run = try desk.file(new(desk) + triage, fault: fault)
        #expect(run.status == 3)
        #expect(run.stdout == "7\n")
        #expect(run.stderr.contains("issue 7 exists, but"))
        #expect(run.stderr.contains(told), "\(run.stderr)")
        let finish = (["--issue", "7"] + triage).joined(separator: " ")
        #expect(
            run.stderr.contains("scripts/file-issue \(finish)\n"),
            "\(run.stderr)"
        )
    }

    /// A value the issue had before is not the one asked for, and
    /// the command that finishes it carries every answer, quoted.
    @Test(
        "an old value left in place is an error",
        arguments: [
            (
                "type-dropped", "type is Task, not Bug",
                ["--no-fields", "--milestone", "Some day"],
                "--no-fields --milestone 'Some day'"
            ),
            (
                "milestone-dropped", "milestone is 69, not None",
                ["--no-fields", "--no-milestone"],
                "--no-fields --no-milestone"
            ),
        ]
    )
    func keptValueFails(
        _ fault: String,
        _ told: String,
        _ answers: [String],
        _ finish: String
    ) throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        try desk.seedIssue(#"{"type": "Task", "milestone": "69"}"#)
        let run = try desk.file(
            ["--issue", "7", "--type", "Bug"] + answers,
            fault: fault
        )
        #expect(run.status == 3)
        #expect(run.stderr.contains(told), "\(run.stderr)")
        #expect(
            run.stderr.hasSuffix("--issue 7 --type Bug \(finish)\n"),
            "\(run.stderr)"
        )
    }

    @Test("a read that lags behind the write is read again")
    func lateReadIsReadAgain() throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        let run = try desk.file(
            new(desk) + Self.triage + ["--no-milestone"],
            fault: "late-read"
        )
        #expect(run.status == 0, "\(run.stderr)")
        #expect(desk.calls.suffix(2) == ["read", "read"])
    }

    @Test("--issue finishes the one that exists and creates none")
    func issueIsFinished() throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        try desk.seedIssue()
        let run = try desk.file(
            ["--issue", "7"] + Self.triage + ["--milestone", "7.0.0"]
        )
        #expect(run.status == 0, "\(run.stderr)")
        #expect(run.stdout == "7\n")
        #expect(!desk.calls.contains("create"))
        #expect(desk.issue["title"] == "old")
        #expect(desk.issue["type"] == "Bug")
        #expect(desk.issue["milestone"] == "70")
    }

    /// Everything that can refuse does so before an issue exists.
    @Test(
        "nothing is created when GitHub cannot take the triage",
        arguments: [
            ("no-effort", "6.5.0", "0 fields offer High/Medium/Low"),
            ("two-efforts", "6.5.0", "2 fields offer High/Medium/Low"),
            ("", "6.4.0", "0 open milestones match '6.4.0'"),
            ("ambiguous", "69", "2 open milestones match '69'"),
            ("discover-down", "6.5.0", "HTTP 502"),
            ("milestones-down", "6.5.0", "HTTP 502"),
            ("discover-list", "6.5.0", "unexpected answer"),
            ("no-gh", "6.5.0", "cannot ask GitHub"),
        ]
    )
    func refusesBeforeCreating(
        _ fault: String,
        _ milestone: String,
        _ told: String
    ) throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        let run = try desk.file(
            new(desk) + Self.triage + ["--milestone", milestone],
            fault: fault
        )
        #expect(run.status == 1)
        #expect(run.stderr.contains(told), "\(run.stderr)")
        #expect(!desk.calls.contains("create"))
        #expect(!run.stderr.contains("exists"))
    }

    /// GitHub may have filed it and lost the answer.
    @Test(
        "an unanswered create says to look before trying again",
        arguments: [
            "create-down", "create-garbled", "create-list", "create-html",
            "create-hang",
        ]
    )
    func unansweredCreateWarns(_ fault: String) throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        // The create is the only call, so no slow lookup before it
        // can spend the timeout.
        let run = try desk.file(
            new(desk) + ["--type", "Bug", "--no-fields", "--no-milestone"],
            fault: fault
        )
        #expect(run.status == 4)
        #expect(run.stdout.isEmpty)
        #expect(run.stderr.contains("look for the issue before trying"))
    }

    @Test("--no-fields leaves the Priority an issue already has")
    func noFieldsSetsNeither() throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        try desk.seedIssue(#"{"title": "old", "PR": "High"}"#)
        let run = try desk.file(
            ["--issue", "7", "--type", "Task", "--no-fields"]
                + ["--no-milestone"]
        )
        #expect(run.status == 0, "\(run.stderr)")
        #expect(desk.issue["PR"] == "High")
    }

    /// GitHub answers a transferred issue's number with another one.
    @Test(
        "a pull request or a transferred issue is not triaged",
        arguments: ["pull-request", "transferred"]
    )
    func otherThingIsRefused(_ fault: String) throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        try desk.seedIssue()
        let run = try desk.file(
            ["--issue", "7"] + Self.triage + ["--no-milestone"],
            fault: fault
        )
        #expect(run.status == 1)
        #expect(run.stderr.contains("7 is no issue here"))
        #expect(!desk.calls.contains("patch"))
    }

    /// Each answer is given or declined, never left out.
    @Test("wrong arguments ask GitHub nothing")
    func wrongArgumentsAreRefused() throws {
        let desk = try FileIssueDesk()
        defer { desk.remove() }
        let empty = desk.root.appendingPathComponent("empty.md")
        try Data("\n".utf8).write(to: empty)
        let binary = desk.root.appendingPathComponent("binary.md")
        try Data([0xFF, 0xFE]).write(to: binary)
        let new = new(desk)
        let titled = ["--title", "x", "--body-file"]
        let none = ["--no-milestone"]
        let wrong: [[String]] = [
            new + Self.triage,
            new + Self.triage + none + ["--milestone", "6.5.0"],
            new + ["--type", "Bug"] + none,
            new + ["--type", "Bug", "--priority", "High"] + none,
            new + ["--type", "Bug", "--effort", "High"] + none,
            new + Self.triage + none + ["--no-fields"],
            new + ["--priority", "High", "--effort", "Low"] + none,
            new + ["--type", "bug", "--no-fields"] + none,
            new + Self.triage + none + ["--effort", "Urgent"],
            new + ["--type", "Bug", "--effort", "Low"] + none
                + ["--priority", "Highest"],
            new + ["--type", "Bug", "--effort", "Low"] + none
                + ["--prio", "High"],
            new + Self.triage + none + ["--issue", "7"],
            ["--title", "x", "--issue", "7"] + Self.triage + none,
            titled + [binary.path] + Self.triage + none,
            ["--title", "x"] + Self.triage + none,
            ["--body-file", desk.body.path] + Self.triage + none,
            ["--title", " ", "--body-file", desk.body.path] + Self.triage
                + none,
            titled + [empty.path] + Self.triage + none,
            titled + ["/nowhere"] + Self.triage + none,
        ]
        for arguments in wrong {
            let run = try desk.file(arguments)
            #expect(run.status == 2, "\(arguments)")
        }
        #expect(desk.calls.isEmpty)
    }
}
