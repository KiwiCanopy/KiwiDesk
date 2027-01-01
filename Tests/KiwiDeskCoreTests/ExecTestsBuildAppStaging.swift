import Foundation
import Testing

/// `scripts/build-app.sh` deletes its disk image staging folder on any
/// exit. The two parts that do it run here as they stand in the script,
/// with stand-ins for the tools that write.
@Suite("A stopped app build leaves no staging folder")
struct ExecTestsBuildAppStaging {
    @Test(
        "a signal during the staging leaves nothing behind",
        arguments: [
            ("ditto", "HUP", 129), ("ditto", "TERM", 143),
            ("hdiutil", "TERM", 143),
            // Long, and past the staging: the signal ends the script.
            ("notarize", "TERM", SIGTERM),
        ]
    )
    func stoppedStaging(
        _ tool: String,
        _ signal: String,
        _ status: Int32
    ) throws {
        let desk = testTemporaryDirectory.appendingPathComponent(
            "build-app-\(UUID().uuidString)"
        )
        let bin = desk.appendingPathComponent("bin")
        let files = FileManager.default
        try files.createDirectory(at: bin, withIntermediateDirectories: true)
        // Signals the script alone, then writes on for a moment.
        for name in ["ditto", "hdiutil", "notarize"] {
            let file = bin.appendingPathComponent(name)
            try """
            #!/bin/sh
            [ \(name) = \(tool) ] || exit 0
            kill -\(signal) $PPID
            sleep 0.5
            mkdir -p dmg-staging
            echo late > dmg-staging/late
            echo late > KiwiDesk-1-partial.dmg

            """.write(to: file, atomically: true, encoding: .utf8)
            try files.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: file.path
            )
        }
        let script = try String(
            contentsOf: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/build-app.sh"),
            encoding: .utf8
        )
        let cleanUp = try part(
            of: script,
            from: "STAGE=\"\"\n",
            to: "\n# Resolve the identity"
        )
        let staging = try part(
            of: script,
            from: "    echo \"==> building $DMG\"\n",
            to: "\n    if [ \"$IDENTITY\" = \"-\" ]; then"
        )
        // Bash waits for a tool, and the run for both: no fixed wait.
        let run = try spawn(
            "/bin/bash",
            [
                "-c",
                """
                set -euo pipefail
                \(cleanUp)
                APP=app DMG=$PWD/app.dmg STAGE=$PWD/dmg-staging
                DMG_PARTIAL=$PWD/KiwiDesk-1-partial.dmg
                \(staging)
                notarize
                echo went on
                """,
            ],
            environment: ["PATH": bin.path + ":/usr/bin:/bin"],
            currentDirectory: desk
        )
        #expect(run.status == status, "\(run.stdout)\(run.stderr)")
        #expect(!run.stdout.contains("went on"))
        if tool == "notarize" { return }
        let left = try files.contentsOfDirectory(atPath: desk.path)
        #expect(left == ["bin"])
    }

    private func part(
        of script: String,
        from start: String,
        to end: String
    ) throws -> Substring {
        let first = try #require(script.range(of: start))
        let rest = script[first.lowerBound...]
        let last = try #require(rest.range(of: end))
        return rest[..<last.lowerBound]
    }
}
