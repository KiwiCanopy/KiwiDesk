import Foundation
import Testing

/// release.yml's upload step, run as the runner runs it against a
/// stand-in `gh`: only a draft's files are replaced. A published
/// archive is one the feed has signed and the Nix flake has hashed.
@Suite("A published release keeps its files")
struct PublishedReleaseStaysTests {
    /// The step's outcome and every `gh` call it made.
    private func upload(
        isDraft: String
    ) throws -> (run: ScriptRun, calls: String) {
        let step = try workflowStep(
            "Draft the release",
            in: try workflowSource("release.yml")
        )
        let parts = step.components(separatedBy: "        run: |\n")
        try #require(parts.count == 2)
        let folder =
            testTemporaryDirectory
            .appendingPathComponent("gh-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        let gh = folder.appendingPathComponent("gh")
        try """
        #!/bin/bash
        echo "$*" >> "$CALLS"
        case "$*" in
          *isDraft*) echo "$IS_DRAFT" ;;
          *assets*) echo "KiwiDesk-9.9.9-unnotarized.zip" ;;
        esac
        """.write(to: gh, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: gh.path
        )
        let calls = folder.appendingPathComponent("calls")
        let run = try spawn(
            "/bin/bash",
            ["-e", "-c", parts[1]],
            environment: [
                "PATH": "\(folder.path):/usr/bin:/bin",
                "CALLS": calls.path,
                "IS_DRAFT": isDraft,
                "TAG": "v9.9.9",
                "VERSION": "9.9.9",
                "ARCHIVE": "build/KiwiDesk-9.9.9.zip",
                "IMAGE": "build/KiwiDesk-9.9.9.dmg",
                "SIDECAR": "build/KiwiDesk-9.9.9.zip.edsig",
            ]
        )
        return (run, try String(contentsOf: calls, encoding: .utf8))
    }

    /// Empty is an unanswered read, which is no proof of a draft.
    @Test("a published release is refused", arguments: ["false", ""])
    func publishedIsRefused(_ isDraft: String) throws {
        let (run, calls) = try upload(isDraft: isDraft)
        #expect(run.status == 1, "\(run.stdout)\(run.stderr)")
        #expect(run.stdout.contains("::error::"), "\(run.stdout)")
        for verb in ["upload", "delete-asset", "edit", "create"] {
            #expect(!calls.contains("release \(verb)"), "\(calls)")
        }
    }

    @Test("a draft gets the new files")
    func draftIsReplaced() throws {
        let (run, calls) = try upload(isDraft: "true")
        #expect(run.status == 0, "\(run.stdout)\(run.stderr)")
        #expect(calls.contains("release delete-asset"), "\(calls)")
        #expect(calls.contains("release upload v9.9.9"), "\(calls)")
    }
}
