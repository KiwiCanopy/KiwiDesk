import Foundation
import Testing

/// What `scripts/mutate` builds for a proof (#4492): nothing where
/// the tests cannot run the mutated code, and one test target where
/// the filter names one. Each test runs the real script on a
/// `MutateScopeDesk`.
@Suite("Mutation harness builds what a proof needs")
struct MutateScopeTests {
    private typealias Desk = MutateScopeDesk
    private let desk = Desk()

    /// The parity row is the trap: without a rebuild it reds on a
    /// mutation it cannot see.
    @Test(
        "a verdict needs a build only where the tests run the code",
        arguments: [
            ("ScanTests", Desk.source, "red", false),
            ("BehaviourTests", Desk.source, "red", true),
            ("ParityTests", Desk.source, "GREEN", true),
            ("ViaHelperTests", Desk.source, "red", true),
            ("ScanTests", "notes.txt", "red", false),
            ("BehaviourTests", "notes.txt", "GREEN", false),
            ("ScanTests", "Tests/AppTests/ScanTests.swift", "GREEN", true),
            ("ScanTests", "Tests/AppTests/Helper.swift", "GREEN", true),
            ("ScanTests", "Tests/Two/O.swift", "GREEN", false),
            ("ScanTests", "Vendor/CApp/c.c", "GREEN", true),
            ("BehaviourTests", "./" + Desk.source, "red", true),
            ("BehaviourTests", "bin/../" + Desk.source, "red", true),
        ]
    )
    func buildsWhereNeeded(
        _ suite: String,
        _ file: String,
        _ verdict: String,
        _ builds: Bool
    ) throws {
        let repo = try desk.makeRepo()
        if file.hasPrefix("Tests/AppTests/") {
            // A suite of its own to mutate, green either way.
            let path = repo.appendingPathComponent(file)
            let text = try String(contentsOf: path, encoding: .utf8)
            try desk.write(text + "// alpha\n", file, repo)
            try spawn(
                "/usr/bin/git",
                [
                    "-c", "user.name=t", "-c", "user.email=t@t",
                    "commit", "-qam", "text",
                ],
                currentDirectory: repo
            )
        }
        let (run, calls) = try desk.prove(repo, [(suite, file, "beta")])
        #expect(run.stdout == "\(suite)  \(verdict)\n", "\(run.stderr)")
        // A red runs once more, on the restored source.
        try #require(calls.count == (verdict == "red" ? 3 : 2), "\(calls)")
        #expect(!calls[0].contains("--skip-build"))
        #expect(
            calls[1...].allSatisfy { $0.contains("--skip-build") != builds }
        )
        #expect(calls.allSatisfy { $0.contains("--test-product AppTests") })
    }

    /// A rebuilt mutation leaves its code in the binary, so the runs
    /// that skip the build go first, whatever the spec's order.
    @Test("a run without a build never meets another mutation's binary")
    func readsBeforeBuilds() throws {
        let repo = try desk.makeRepo()
        let (run, calls) = try desk.prove(
            repo,
            [
                ("BehaviourTests", Desk.source, "beta"),
                ("ScanTests", Desk.source, "beta"),
            ]
        )
        #expect(run.stdout == "BehaviourTests  red\nScanTests       red\n")
        #expect(
            calls.map { $0.contains("--skip-build") }
                == [false, false, true, true, false, false]
        )
        #expect(run.stderr.contains("not type-checked: ScanTests\n"))
    }

    @Test(
        "a doubt builds",
        arguments: ["--rebuild", "--no-baseline", "silent", "nm"]
    )
    func doubtBuilds(_ doubt: String) throws {
        let repo = try desk.makeRepo()
        let flag = doubt.hasPrefix("--")
        if doubt == "nm" {
            try desk.write(
                "#!/bin/sh\n/usr/bin/nm \"$@\"\nexit 1\n",
                "bin/nm",
                repo
            )
        } else if !flag {
            try desk.write("", doubt, repo)
        }
        let (run, calls) = try desk.prove(
            repo,
            [("ScanTests", Desk.source, "beta")],
            flag ? [doubt] : []
        )
        #expect(run.stdout == "ScanTests  red\n", "\(run.stderr)")
        #expect(!calls.contains { $0.contains("--skip-build") })
        #expect(calls.count == (doubt == "--no-baseline" ? 1 : 3))
    }

    @Test(
        "a mutation that does not parse proves nothing",
        arguments: [("ScanTests", Desk.source), ("ElseTests", Desk.elsewhere)]
    )
    func brokenTextIsNoProof(_ suite: String, _ file: String) throws {
        let repo = try desk.makeRepo()
        let (run, _) = try desk.prove(repo, [(suite, file, "\"(")])
        #expect(run.stdout == "\(suite)  BUILD-BROKE\n", "\(run.stderr)")
        #expect(run.status == 1)
    }

    @Test("a mutation parses in the package's language mode")
    func bareRegexParses() throws {
        let repo = try desk.makeRepo()
        let text = "beta\"\nlet r = /a b+/\nlet s = \""
        let (run, _) = try desk.prove(repo, [("ScanTests", Desk.source, text)])
        #expect(run.stdout == "ScanTests  red\n", "\(run.stderr)")
    }

    /// The target builds, but never the mutated module.
    @Test("a red whose mutation no build compiled is named")
    func uncompiledRedIsNamed() throws {
        let repo = try desk.makeRepo()
        let (run, calls) = try desk.prove(
            repo,
            [
                ("ElseTests", Desk.elsewhere, "beta"),
                ("BehaviourTests", Desk.source, "beta"),
            ]
        )
        #expect(!calls.contains { $0.contains("--skip-build") })
        #expect(run.stderr.contains("not type-checked: ElseTests\n"))
    }

    /// The old time on a file a build saw mutated would tell the next
    /// build that its mutated object is current.
    @Test(
        "only a file no build saw gets its time back",
        arguments: [("ScanTests", true), ("BehaviourTests", false)]
    )
    func fileTime(_ suite: String, _ kept: Bool) throws {
        let repo = try desk.makeRepo()
        let path = repo.appendingPathComponent(Desk.source).path
        let old = Date(timeIntervalSince1970: 1_000_000)
        try FileManager.default.setAttributes(
            [.modificationDate: old],
            ofItemAtPath: path
        )
        _ = try desk.prove(repo, [(suite, Desk.source, "beta")])
        let now = try FileManager.default.attributesOfItem(atPath: path)
        #expect((now[.modificationDate] as? Date == old) == kept)
    }

    @Test(
        "a filter that may match two targets names neither",
        arguments: [
            "ScanTests|OtherTests", "ScanTests|labelled", "ScanTests|f",
            ".|ScanTests", "ScanTests|OtherTestsx?", "ScanTest[s]",
        ]
    )
    func sharedFilterNamesNoTarget(_ filter: String) throws {
        let repo = try desk.makeRepo()
        let (_, calls) = try desk.prove(
            repo,
            [(filter, Desk.source, "beta")]
        )
        #expect(!calls.isEmpty)
        #expect(!calls.contains { $0.contains("--test-product") })
        #expect(!calls.contains { $0.contains("--skip-build") })
    }

    /// `scripts/gate-bin/swift` refuses to skip a build of every
    /// target after a run that built one.
    @Test("the baseline of every target runs last")
    func wideBaselineRunsLast() throws {
        let repo = try desk.makeRepo()
        let (_, calls) = try desk.prove(
            repo,
            [
                ("ScanTests|OtherTests", "notes.txt", "beta"),
                ("ScanTests", "notes.txt", "beta"),
            ]
        )
        try #require(calls.count == 5, "\(calls)")
        #expect(calls[0].contains("--test-product"))
        #expect(!calls[1].contains("--test-product"))
        #expect(calls[2...].allSatisfy { $0.contains("--skip-build") })
    }
}
