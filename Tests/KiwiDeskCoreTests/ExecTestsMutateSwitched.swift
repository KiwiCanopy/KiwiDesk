import Foundation
import Testing

private let temp = MutateSwitchDesk.temp

/// `scripts/mutate --switched` (#4501): one build for a list, and a
/// verdict no switch can change. Named into the `ExecTests` partition:
/// it holds real child processes.
@Suite("Mutation harness compiles a list once")
struct ExecTestsMutateSwitched {
    private let desk = MutateSwitchDesk()

    /// Statements for an expression and back, a function inside
    /// another, code under `#if`, a deleted statement, two rows on one
    /// function: none may cost the others their one build.
    @Test("rows of every shape run from one build")
    func oneBuildProvesTheList() throws {
        let repo = try desk.makeRepo()
        let (run, builds) = try desk.prove(
            repo,
            [
                ("value", "SizeTests", "1 + 0", "2"),
                ("body", "SizeTests", "1 + 0", "let two = 2\nreturn two"),
                ("inert", "SizeTests", "1 + 0", "0 + 1"),
                ("inner", "NameTests", "\"b\"", "\"c\""),
                ("outer", "NameTests", "first + last()", "last()"),
                ("getter", "SmallTests", "size() < 5", "size() > 5"),
                ("under #if", "LogTests", "log += \"y\"", ""),
                ("deleted", "LogTests", "log += \"z\"", ""),
                ("init", "SeedTests", "seed = 4", ""),
            ]
        )
        #expect(
            run.stdout == """
                value      red
                body       red
                inert      GREEN
                inner      red
                outer      red
                getter     red
                under #if  red
                deleted    red
                init       red

                """,
            "\(run.stderr)"
        )
        #expect(!run.stderr.contains("not switched"), "\(run.stderr)")
        #expect(!run.stderr.contains("not type-checked"))
        #expect(builds == 1)
    }

    /// Each names its own reason, and the last row, beside a broken
    /// one, stays switched.
    @Test("a row that cannot be switched is built on its own")
    func theRestIsRebuilt() throws {
        let repo = try desk.makeRepo()
        let (run, _) = try desk.prove(
            repo,
            [
                ("stored", "LimitTests", "limit = 3", "limit = 4"),
                ("opaque", "ShapeTests", "1 + 1", "3"),
                ("split", "IdleTests", " 9 ", " 9 }\nfunc more() { "),
                ("unread", "IdleTests", " 9 ", " 8 "),
                ("broken", "SmallTests", "size() < 5", "size() < \"5\""),
                ("quiet", "QuietTests", "1 + 0", "2"),
                ("fragile", "FragileTests", "1 + 0", "2"),
                ("minds", "MindTests", "1 + 0", "0 + 1"),
                ("stuck", "StuckTests", "1 + 0", "2"),
                ("beside", "SmallTests", "size() < 5", "size() > 5"),
            ]
        )
        #expect(
            run.stdout == """
                stored   red
                opaque   red
                split    GREEN
                unread   GREEN
                broken   BUILD-BROKE
                quiet    GREEN
                fragile  red
                minds    GREEN
                stuck    red
                beside   red

                """,
            "\(run.stderr)"
        )
        for told in [
            "outside a function body: stored",
            "in a function returning `some`: opaque",
            "it changes where a function ends: split",
            "GREEN with the switch, but its code never ran: unread",
            "it does not compile beside the original: broken",
            "its tests are red with the switches in: quiet",
            "CRASHED with the switch: fragile",
            "its tests are red with the switches in: minds",
            "its tests are red once a switch was on: stuck",
        ] {
            #expect(run.stderr.contains(told), "\(told): \(run.stderr)")
        }
        #expect(!run.stderr.contains(": beside\n"), "\(run.stderr)")
    }

    /// A guard over source text sees the mutation in the copy, though
    /// no switched code runs.
    @Test("a red whose code never ran is named")
    func unreachedRedIsNamed() throws {
        let repo = try desk.makeRepo()
        let (run, _) = try desk.prove(
            repo,
            [("scanned", "ScanTests", " 9 ", " 7 ")]
        )
        #expect(run.stdout == "scanned  red\n", "\(run.stderr)")
        #expect(run.stderr.contains("the mutated code never ran"))
        #expect(run.stderr.contains("reads the source: scanned\n"))
    }

    /// No build here compiles the file, so code that cannot compile
    /// is a red all the same, and has to say so.
    @Test("a switched red no compiler saw is named")
    func uncompiledRedIsNamed() throws {
        let repo = try desk.makeRepo()
        let (run, _) = try desk.prove(
            repo,
            [("side", "SideTests", " 6 ", " missing ")]
        )
        #expect(run.stdout == "side  red\n", "\(run.stderr)")
        #expect(run.stderr.contains("so not type-checked: side\n"))
    }

    /// This tree has its build; the copy would need another whole one.
    @Test("a row that is not switched runs in this tree, and is undone")
    func theRestRunsHere() throws {
        let repo = try desk.makeRepo()
        let source = repo.appendingPathComponent(MutateSwitchDesk.source)
        let before = try Data(contentsOf: source)
        let (run, _) = try desk.prove(
            repo,
            [("stored", "LimitTests", "limit = 3", "limit = 4")]
        )
        #expect(run.stdout == "stored  red\n", "\(run.stderr)")
        #expect(try Data(contentsOf: source) == before)
        let binary = repo.appendingPathComponent("binary").path
        #expect(FileManager.default.fileExists(atPath: binary))
    }

    /// The others have their verdicts by then.
    @Test(
        "a row whose own baseline fails costs only itself",
        arguments: [
            ("BadTests", "", "NO-BASELINE", "red"),
            ("^$", "", "NO-BASELINE", "NO-TESTS"),
            ("LimitTests", "late-no-slot", "NO-SLOT", "NO-SLOT"),
        ]
    )
    func lateBaselineKeepsTheTable(
        _ filter: String,
        _ fault: String,
        _ verdict: String,
        _ baseline: String
    ) throws {
        let repo = try desk.makeRepo()
        let (run, _) = try desk.prove(
            repo,
            [
                ("value", "SizeTests", "1 + 0", "2"),
                ("later", filter, "limit = 3", "limit = 4"),
            ],
            fault: fault
        )
        #expect(
            run.stdout == "value  red\nlater  \(verdict)\n",
            "\(run.stderr)"
        )
        #expect(run.status == 1)
        let told = "--- baseline '\(filter)': \(baseline)\n"
        #expect(run.stderr.contains(told), "\(run.stderr)")
    }

    @Test(
        "two targets are built at once",
        arguments: [
            ["SizeTests|OtherTests"], ["SizeTests", "OtherTests"],
        ]
    )
    func oneBuildForAllTargets(_ filters: [String]) throws {
        let repo = try desk.makeRepo()
        let (run, builds) = try desk.prove(
            repo,
            filters.map { ("row", $0, "1 + 0", "2") }
        )
        let table = String(repeating: "row  red\n", count: filters.count)
        #expect(run.stdout == table, "\(run.stderr)")
        #expect(!run.stderr.contains("not switched"), "\(run.stderr)")
        #expect(builds == 1)
        // The stub compiles all of it whatever target it is asked for.
        let calls = try String(
            contentsOf: repo.appendingPathComponent("calls"),
            encoding: .utf8
        )
        #expect(calls.hasPrefix("build --build-tests\n"), "\(calls)")
    }

    @Test("a build that fails without a line leaves every row to its own")
    func unnamedFailureRebuilds() throws {
        let repo = try desk.makeRepo()
        let (run, _) = try desk.prove(
            repo,
            [("value", "SizeTests", "1 + 0", "2")],
            fault: "silent"
        )
        #expect(run.stdout == "value  red\n", "\(run.stderr)")
        #expect(run.stderr.contains("failed and named no mutation: value"))
    }

    @Test(
        "it refuses the options it would ignore",
        arguments: [["--rebuild"], ["--no-baseline"], ["--test-cmd", "x"]]
    )
    func refusesOtherOptions(_ more: [String]) throws {
        let repo = try desk.makeRepo()
        let row = ("value", "SizeTests", "1 + 0", "2")
        let (run, builds) = try desk.prove(repo, [row], more)
        #expect(run.status == 2)
        #expect(builds == 0)
    }

    @Test("a switched row never touches the tree, and copies go")
    func leavesNothingBehind() throws {
        let repo = try desk.makeRepo()
        let source = repo.appendingPathComponent(MutateSwitchDesk.source)
        let before = try modified(source)
        // What killed runs leave, here and in another session's temp
        // dir: no process has these ids.
        let marker = "kiwidesk-mutate.pid"
        try desk.write(
            "99999998",
            "\(temp)/kiwidesk-mutate-a/\(marker)",
            repo
        )
        try desk.addTree(["--detach", "elsewhere/b/tree"], repo)
        try desk.write("99999999", "elsewhere/b/\(marker)", repo)
        #expect(try desk.copies(repo).count == 2)
        let row = ("value", "SizeTests", "1 + 0", "2")
        let (run, _) = try desk.prove(repo, [row])
        #expect(run.stdout == "value  red\n", "\(run.stderr)")
        #expect(try modified(source) == before)
        #expect(try desk.copies(repo) == [])
        let (failed, _) = try desk.prove(repo, [row], fault: "no-slot")
        #expect(failed.status == 3, "\(failed.stderr)")
        #expect(try desk.copies(repo) == [])
    }

    /// Named and laid out as a copy, yet without the harness's own
    /// file: a lane's work, a clone, somebody's notes.
    @Test(
        "another's folder is never deleted",
        arguments: [
            (["-b", "lane"], "\(temp)/kiwidesk-mutate-4501"),
            (
                ["--detach"],
                "\(temp)/kiwidesk-mutate-99999999-abcdefgh/tree"
            ),
            (["--detach"], "elsewhere/kiwidesk-mutate-99999999/tree"),
            (
                nil,
                "\(temp)/kiwidesk-mutate-99999999-settings"
            ),
        ]
    )
    func sparesOthers(_ tree: [String]?, _ path: String) throws {
        let repo = try desk.makeRepo()
        if let tree { try desk.addTree(tree + [path], repo) }
        try desk.write("mine", path + "/new.txt", repo)
        let row = ("value", "SizeTests", "1 + 0", "2")
        let (run, _) = try desk.prove(repo, [row])
        #expect(run.stdout == "value  red\n", "\(run.stderr)")
        let kept = repo.appendingPathComponent(path + "/new.txt")
        #expect(try String(contentsOf: kept, encoding: .utf8) == "mine")
    }

    @Test("a copy whose run is still going stays")
    func sparesALiveRun() throws {
        let repo = try desk.makeRepo()
        let path =
            "\(temp)/kiwidesk-mutate-live/kiwidesk-mutate.pid"
        let mine = ProcessInfo.processInfo.processIdentifier
        try desk.write("\(mine)", path, repo)
        let row = ("value", "SizeTests", "1 + 0", "2")
        let (run, _) = try desk.prove(repo, [row])
        #expect(run.stdout == "value  red\n", "\(run.stderr)")
        #expect(try desk.copies(repo) == ["kiwidesk-mutate-live"])
    }

    @Test("a stopped run deletes its copy")
    func stoppedRunDeletesItsCopy() throws {
        let repo = try desk.makeRepo()
        try desk.writeSpec([("value", "SizeTests", "1 + 0", "2")], repo)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [
            "python3", desk.harness.script.path, "spec.json", "--switched",
        ]
        process.environment = desk.environment(repo, "hang")
        process.currentDirectoryURL = repo
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        let started = repo.appendingPathComponent("calls.pid").path
        let end = Date().addingTimeInterval(120)
        while !FileManager.default.fileExists(atPath: started) {
            try #require(Date() < end, "the build never started")
            usleep(50_000)
        }
        #expect(try desk.copies(repo).count == 2)
        process.terminate()
        process.waitUntilExit()
        #expect(process.terminationStatus == 130)
        #expect(try desk.copies(repo) == [])
    }

    private func modified(_ file: URL) throws -> Date? {
        try FileManager.default.attributesOfItem(atPath: file.path)[
            .modificationDate
        ] as? Date
    }
}
