import Foundation
import Testing

/// The secrets the workflows use beside the signing keys sit in the
/// `automation` environment, which admits only `main` and `v*` tags: a
/// repository secret can be read from any branch.
@Suite("Workflow secrets stay in their environment")
struct AutomationSecretsTests {
    private static let check = "automation-secrets-check.yml"

    /// Without the last line every run adds a deployment record.
    private static let environment = """

            environment:
              name: automation
              deployment: false

        """

    private func secrets(in text: String) -> [String] {
        text.components(separatedBy: "\n")
            .filter {
                !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#")
            }
            .joined(separator: "\n")
            .matches(of: #/secrets\.(\w+)/#.ignoresCase())
            .map { $0.output.1.uppercased() }
            .filter { $0 != "GITHUB_TOKEN" }
    }

    /// Every secret read under `automation`, by file, every one read
    /// under no environment, and the jobs in `release`.
    private func census() throws -> (
        behind: [String: Set<String>], open: Set<String>,
        release: [String]
    ) {
        // What `release` holds; any other read there is a repository
        // secret's.
        let signing = #/^(MACOS_CERT|NOTARY_|SPARKLE_PRIVATE)/#
        // An index or `toJSON(secrets)`, which hands a job every secret.
        let unnamed = #/\$\{\{(?:(?!\}\}).)*\bsecrets\b(?!\.\w)/#
            .dotMatchesNewlines().ignoresCase()
        var release: [String] = []
        var behind: [String: Set<String>] = [:]
        var open: Set<String> = []
        for file in try workflowFileNames() {
            let yaml = try workflowSource(file)
            #expect(!yaml.contains("secrets: inherit"), "\(file)")
            #expect(
                yaml.firstMatch(of: unnamed) == nil,
                "\(file) reads a secret without naming it"
            )
            var inJobs = 0
            for job in CiPathFilterTests.jobIDs(in: yaml) {
                let block = try #require(
                    CiPathFilterTests.jobBlock(job, in: yaml)
                )
                let names = secrets(in: block)
                inJobs += names.count
                if block.contains("\n    environment: release\n") {
                    release.append("\(file) ▸ \(job)")
                    open.formUnion(
                        names.filter { $0.firstMatch(of: signing) == nil }
                            .map { "\(file) ▸ \($0)" }
                    )
                } else if block.contains(Self.environment) {
                    behind[file, default: []].formUnion(names)
                } else {
                    open.formUnion(names.map { "\(file) ▸ \($0)" })
                }
            }
            #expect(
                inJobs == secrets(in: yaml).count,
                "\(file) reads a secret outside a job"
            )
        }
        return (behind, open, release)
    }

    @Test("a secret is read only by a job in its environment")
    func secretsNeedAnEnvironment() throws {
        let census = try census()
        #expect(census.open.sorted() == [])
        #expect(
            census.release.sorted() == [
                "release-keys-check.yml ▸ check", "release.yml ▸ release",
            ]
        )
    }

    /// A secret the check skips would stay untried behind a green run.
    @Test("the check tries every secret the workflows read")
    func checkTriesEverySecret() throws {
        let behind = try census().behind
        let checked = try #require(behind[Self.check])
        let used = behind.filter { $0.key != Self.check }
            .values.reduce(into: Set()) { $0.formUnion($1) }
        #expect(used.count >= 7)
        #expect(checked == used)
        let script = try String(
            contentsOf: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/check-automation-secrets"),
            encoding: .utf8
        )
        let tried = script.matches(
            of: #/(?m)^try_(?:deploy_key|token|url) (\w+) /#
        )
        #expect(Set(tried.map { String($0.output.1) }) == used)
    }
}
