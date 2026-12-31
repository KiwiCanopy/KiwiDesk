import Foundation
import Testing

/// release.yml's own check for the signing values, run as the runner
/// runs it: this repository never drafts an unsigned release because
/// a value went missing, and a fork still can.
@Suite("A release here needs every signing value")
struct ReleaseKeysRequiredTests {
    private static let values = [
        "CERT", "CERT_PASSWORD", "NOTARY_KEY", "NOTARY_KEY_ID",
        "NOTARY_ISSUER_ID", "SPARKLE_KEY",
    ]

    private func detect(
        without missing: String?,
        fork: String
    ) throws -> ScriptRun {
        let step = try workflowStep(
            "Detect signing credentials",
            in: try workflowSource("release.yml")
        )
        let parts = step.components(separatedBy: "        run: |\n")
        try #require(parts.count == 2)
        for name in Self.values {
            #expect(parts[0].contains("          \(name): ${{ secrets."))
        }
        #expect(
            parts[0].contains(
                "          FORK: ${{ github.event.repository.fork }}"
            )
        )
        let output =
            testTemporaryDirectory
            .appendingPathComponent("output-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: output) }
        try Data().write(to: output)
        var environment = [
            "PATH": "/usr/bin:/bin",
            "GITHUB_OUTPUT": output.path,
            "FORK": fork,
        ]
        for name in Self.values {
            environment[name] = name == missing ? "" : "x"
        }
        return try spawn(
            "/bin/bash",
            ["-e", "-c", parts[1]],
            environment: environment
        )
    }

    @Test("a missing value stops the run", arguments: values)
    func missingValueStops(_ name: String) throws {
        let run = try detect(without: name, fork: "false")
        #expect(run.status == 1, "\(run.stdout)\(run.stderr)")
        #expect(run.stdout.contains("::error::"), "\(run.stdout)")
    }

    @Test("an unknown repository counts as this one")
    func unknownIsRequired() throws {
        #expect(try detect(without: "CERT", fork: "").status == 1)
    }

    @Test("a full set passes, and a fork needs none")
    func fullSetPasses() throws {
        let full = try detect(without: nil, fork: "false")
        #expect(full.status == 0, "\(full.stdout)\(full.stderr)")
        for name in Self.values {
            let fork = try detect(without: name, fork: "true")
            #expect(fork.status == 0, "\(fork.stdout)\(fork.stderr)")
        }
    }
}
