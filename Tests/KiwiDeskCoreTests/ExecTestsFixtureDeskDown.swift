import Foundation
import Testing

/// `fixture-desk.sh down` puts the owner's config link and snapshots
/// back only once its own KiwiDesk has quit: one still running would
/// read and write them. Run under a scratch `HOME`, on a stand-in
/// whose whole command is the bundle's executable, as `pids_of` asks.
@Suite("fixture-desk down stops where its KiwiDesk stays")
struct ExecTestsFixtureDeskDown {
    @Test(
        "the desk goes back only once its KiwiDesk is gone",
        arguments: [true, false]
    )
    func putsBackOnlyOnceGone(stays: Bool) throws {
        let files = FileManager.default
        let home = testTemporaryDirectory.appendingPathComponent(
            "fixture-down-\(UUID().uuidString)"
        )
        defer { try? files.removeItem(at: home) }
        let state = home.appendingPathComponent("desk")
        let config = home.appendingPathComponent(".config")
        let machine = home.appendingPathComponent(
            "Library/Application Support/KiwiDesk"
        )
        let aside = state.appendingPathComponent("aside")
        let desk = state.appendingPathComponent("config")
        for dir in [state, config, machine, aside, desk] {
            try files.createDirectory(
                at: dir,
                withIntermediateDirectories: true
            )
        }
        let owner = home.appendingPathComponent("owner").path
        let link = config.appendingPathComponent("KiwiDesk").path
        let fixture = desk.path
        try files.createSymbolicLink(
            atPath: link,
            withDestinationPath: fixture
        )
        let kept = aside.appendingPathComponent(".state_snapshot")
        try Data("owner".utf8).write(to: kept)
        // The fixture's own, with no owner's to replace it.
        let own = machine.appendingPathComponent(".session_snapshot")
        try Data("fixture".utf8).write(to: own)
        let bundle = home.appendingPathComponent("Scratch/KiwiDesk.app").path
        try "prev=\nmine=\(bundle)\nlink=\(owner)\n".write(
            to: state.appendingPathComponent("state"),
            atomically: true,
            encoding: .utf8
        )

        // `cat` on a pipe this test holds: it runs until ended, and an
        // ignored TERM outlives the `exec`.
        let app = Process()
        let input = Pipe()
        app.executableURL = URL(fileURLWithPath: "/bin/bash")
        app.arguments = [
            "-c",
            (stays ? "trap '' TERM; " : "") + "exec -a \"$0\" /bin/cat",
            bundle + "/Contents/MacOS/KiwiDesk",
        ]
        app.standardInput = input
        app.standardOutput = FileHandle.nullDevice
        try app.run()
        defer {
            kill(app.processIdentifier, SIGKILL)
            app.waitUntilExit()
        }
        let up = pollBlocking {
            commandLine(of: app.processIdentifier)
                == bundle + "/Contents/MacOS/KiwiDesk"
        }
        try #require(up, "the stand-in never started")

        func down() throws -> (status: Int32, stderr: String) {
            let run = try spawn(
                "/bin/bash",
                [
                    scriptFixtureRepoRoot().appendingPathComponent(
                        ".claude/skills/measure-work/scripts/fixture-desk.sh"
                    ).path,
                    "down", state.path,
                ],
                environment: ["HOME": home.path]
            )
            return (run.status, run.stderr)
        }
        let run = try down()
        #expect((run.status == 0) == !stays, "\(run.stderr)")
        #expect(run.stderr.contains("nothing was put back") == stays)
        #expect(
            try files.destinationOfSymbolicLink(atPath: link)
                == (stays ? fixture : owner)
        )
        // Left aside, a second `down` still finds it.
        #expect(files.fileExists(atPath: kept.path) == stays)
        #expect(files.fileExists(atPath: own.path) == stays)
        guard !stays else { return }
        // A `down` too many leaves what the first one put back.
        #expect(try down().status == 0)
        let back = machine.appendingPathComponent(".state_snapshot")
        #expect(try String(contentsOf: back, encoding: .utf8) == "owner")
        // One still aside goes back wherever the link points.
        try Data("aside".utf8).write(to: kept)
        #expect(try down().status == 0)
        #expect(try String(contentsOf: back, encoding: .utf8) == "aside")
    }

    private func commandLine(of pid: pid_t) -> String? {
        try? spawn("/bin/ps", ["-ww", "-o", "command=", "-p", "\(pid)"])
            .stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
