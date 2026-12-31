import Foundation
import Testing

/// What a workflow lets other people's code do (#4011): every
/// action runs at a commit nobody can move, every token's scope is
/// written in the file rather than left to a repository setting,
/// and a checkout leaves no token behind for a later step to read.
@Suite("Workflow actions, tokens and credentials")
struct WorkflowSupplyChainTests {
    private static let checkout = "actions/checkout"

    /// One `uses:` line, and the rest of its step.
    private struct Use {
        let file: String
        /// The value with its trailing comment.
        let value: String
        let step: [String]
        var action: String { String(value.prefix { $0 != "@" }) }
    }

    /// Every `uses:` step of every workflow, as the raw lines: the
    /// version comment is part of the subject.
    private func uses() throws -> [Use] {
        var out: [Use] = []
        for file in try workflowFileNames() {
            let url = scriptFixtureRepoRoot()
                .appendingPathComponent(".github/workflows/\(file)")
            let lines = try String(contentsOf: url, encoding: .utf8)
                .components(separatedBy: "\n")
            for (index, line) in lines.enumerated() {
                let body = line.trimmingCharacters(in: .whitespaces)
                let key =
                    body.hasPrefix("- ")
                    ? body.dropFirst(2).trimmingCharacters(in: .whitespaces)
                    : body
                guard key.hasPrefix("uses:") else {
                    // YAML has other spellings, which would go unread.
                    // `\x22` is the quote: a bare one here reads as an
                    // open string to `SourceScan`'s blanker.
                    let other = #/\buses[\x22']?\s*:/#
                    #expect(
                        key.hasPrefix("#")
                            || key.firstMatch(of: other) == nil,
                        "\(file):\(index + 1) spells uses: otherwise"
                    )
                    continue
                }
                let indent =
                    line.prefix { $0 == " " }.count
                    + body.count - key.count
                let rest = lines[(index + 1)...].prefix { next in
                    let blank = next.allSatisfy { $0 == " " }
                    return !blank
                        && next.prefix { $0 == " " }.count >= indent
                }
                out.append(
                    Use(
                        file: file,
                        value: key.dropFirst("uses:".count)
                            .trimmingCharacters(in: .whitespaces),
                        step: rest.map {
                            $0.trimmingCharacters(in: .whitespaces)
                        }
                    )
                )
            }
        }
        // The floor: ci.yml alone holds more than this.
        try #require(out.count > 5, "read \(out.count) uses: lines")
        return out
    }

    /// The comment is what a reader and Dependabot read the version
    /// off; that it names the commit's own tag is review's.
    @Test("every action is pinned to a commit, its version beside it")
    func actionsArePinned() throws {
        let pin = #/[\w.-]+(/[\w.-]+)+@[0-9a-f]{40} # v\d+\.\d+\.\d+/#
        for use in try uses() where !use.value.hasPrefix("./") {
            #expect(
                use.value.wholeMatch(of: pin) != nil,
                "\(use.file) runs \(use.value) at a movable ref"
            )
        }
    }

    /// One action at two commits means a bump missed a file.
    @Test("one action is pinned to one commit everywhere")
    func pinsAgree() throws {
        for (action, all) in Dictionary(grouping: try uses(), by: \.action) {
            let values = Set(all.map(\.value))
            #expect(values.count == 1, "\(action): \(values.sorted())")
        }
    }

    /// A step that pushes names the credential it pushes with; every
    /// other checkout would leave the job's token in `.git/config`.
    @Test("a checkout keeps no token, or names its own")
    func checkoutsKeepNoToken() throws {
        let checkouts = try uses().filter { $0.action == Self.checkout }
        try #require(!checkouts.isEmpty, "no checkout read")
        for use in checkouts {
            let optsOut = use.step.contains("persist-credentials: false")
            let own = use.step.contains {
                $0.hasPrefix("token: ") || $0.hasPrefix("ssh-key: ")
            }
            #expect(
                optsOut || own,
                "\(use.file): a checkout persists the job's token"
            )
        }
    }

    /// The keys that sign the app and its updates belong in the
    /// `release` environment, which admits only `v*` tags and `main`.
    /// A job that reads one without it takes a repository secret,
    /// which any branch's workflow can read.
    @Test("a signing key is read only in the release environment")
    func signingKeysNeedTheEnvironment() throws {
        let key = #/(MACOS_CERT|NOTARY_|SPARKLE_PRIVATE)/#.ignoresCase()
        let anySecret = #/toJSON\(\s*secrets|secrets:\s*inherit/#
        let release = try secretNames("release", of: "release.yml")
        var behind: [String] = []
        var open: [String] = []
        for file in try workflowFileNames() {
            let yaml = try workflowSource(file)
            #expect(yaml.firstMatch(of: anySecret) == nil, "\(file)")
            let lines = yaml.components(separatedBy: "\n").filter { line in
                line.contains("secrets")
                    && (line.firstMatch(of: key) != nil
                        || release.contains { line.contains($0) })
            }
            var inJobs = 0
            for job in CiPathFilterTests.jobIDs(in: yaml) {
                let block = try #require(
                    CiPathFilterTests.jobBlock(job, in: yaml)
                )
                let count = block.components(separatedBy: "\n")
                    .filter(lines.contains).count
                guard count > 0 else { continue }
                inJobs += count
                if block.contains("\n    environment: release\n") {
                    behind.append("\(file) ▸ \(job)")
                } else {
                    open.append("\(file) ▸ \(job)")
                }
            }
            #expect(
                inJobs == lines.count,
                "\(file) reads a key outside a job"
            )
        }
        #expect(
            behind.sorted() == [
                "release-keys-check.yml ▸ check", "release.yml ▸ release",
            ]
        )
        #expect(open.isEmpty, "\(open)")
    }

    private func secretNames(
        _ job: String,
        of file: String
    ) throws -> Set<String> {
        let block = try #require(
            CiPathFilterTests.jobBlock(job, in: try workflowSource(file))
        )
        let names = block.matches(of: #/secrets\.(\w+)/#)
            .map { String($0.output.1) }
        return Set(names).subtracting(["GITHUB_TOKEN"])
    }

    /// A value the release reads and the check does not would stay
    /// untried behind a green check.
    @Test("the key check tries every value the release reads")
    func checkTriesEveryReleaseKey() throws {
        let release = try secretNames("release", of: "release.yml")
        #expect(release.count >= 6)
        #expect(
            try secretNames("check", of: "release-keys-check.yml")
                == release
        )
        let script = try String(
            contentsOf: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/check-release-keys"),
            encoding: .utf8
        )
        let loop = try #require(
            script.firstMatch(of: #/for name in ([A-Z0-9_\s\\]+); do/#)
        )
        let tried = loop.output.1.split {
            !($0.isLetter || $0.isNumber || $0 == "_")
        }
        #expect(Set(tried.map(String.init)) == release)
        // The loop asks only whether a value is there.
        for name in release {
            #expect(script.contains("\"$\(name)\""), "\(name) is not tried")
        }
    }

    @Test("every workflow states its token's scope")
    func permissionsAreStated() throws {
        for file in try workflowFileNames() {
            let yaml = try workflowSource(file)
            #expect(!yaml.contains("write-all"), "\(file)")
            if yaml.contains("\npermissions:") { continue }
            let jobs = CiPathFilterTests.jobIDs(in: yaml)
            try #require(!jobs.isEmpty, "\(file): no job read")
            for job in jobs {
                let block = CiPathFilterTests.jobBlock(job, in: yaml)
                #expect(
                    block?.contains("\n    permissions:") == true,
                    "\(file) ▸ \(job) leaves its token to a setting"
                )
            }
        }
    }
}
