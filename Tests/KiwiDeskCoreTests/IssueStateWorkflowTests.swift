import Foundation
import Testing

/// `.github/workflows/issue-release-state.yml` (#4310): what starts
/// it, what its token may do, and that every run covers every issue.
@Suite("Issue release state workflow")
struct IssueStateWorkflowTests {
    private static let file = "issue-release-state.yml"

    /// A top-level key's block, down to the next top-level key.
    private func block(_ key: String) throws -> [String] {
        let lines = try workflowSource(Self.file)
            .components(separatedBy: "\n")
        let start = try #require(lines.firstIndex(of: "\(key):"))
        return lines[(start + 1)...]
            .prefix { $0.isEmpty || $0.hasPrefix(" ") }
            .filter { !$0.allSatisfy(\.isWhitespace) }
    }

    /// A pull request event would put a fork near the token.
    @Test("it starts on closes, publications, a schedule and by hand")
    func triggers() throws {
        let on = try block("on")
        let names = on.filter { $0.prefix { $0 == " " }.count == 2 }
        #expect(
            names == [
                "  issues:", "  release:", "  schedule:",
                "  workflow_dispatch:",
            ]
        )
        #expect(on.contains("    types: [closed, reopened]"))
        #expect(on.contains("    types: [published]"))
    }

    @Test("its token writes issues and nothing else")
    func permissions() throws {
        #expect(
            try block("permissions") == [
                "  contents: read", "  issues: write",
                "  pull-requests: read",
            ]
        )
    }

    /// Without `main` a publication would check out the tag; without
    /// the history the tags cannot say what holds a commit.
    @Test("it checks out main with its whole history")
    func checkout() throws {
        let step = try workflowStep(
            "Check out main with its history",
            in: workflowSource(Self.file)
        )
        #expect(step.contains(" ref: main\n"))
        #expect(step.contains(" fetch-depth: 0\n"))
    }

    /// A pending run is replaced by a newer one of its group, so a
    /// group per issue, or a dry run in the writers' group, would let
    /// work be lost that no other run does.
    @Test("one group for all writers, never cancelled, no single issue")
    func coversEveryIssue() throws {
        #expect(
            try block("concurrency") == [
                "  group: >-",
                "    issue-release-state"
                    + "${{ github.event_name == 'workflow_dispatch'",
                "    && !inputs.apply && '-dry' || '' }}",
                "  cancel-in-progress: false",
            ]
        )
        let yaml = try workflowSource(Self.file)
        #expect(!yaml.contains("--issue"))
        #expect(!yaml.contains("github.event.issue"))
    }

    @Test("a run by hand writes only when asked, any other always")
    func dispatchIsDry() throws {
        let yaml = try workflowSource(Self.file)
        let input = try block("on").joined(separator: "\n")
        #expect(input.contains("type: boolean\n        default: false"))
        let step = try workflowStep("Reconcile", in: yaml)
        #expect(
            step.contains(
                "APPLY: ${{ github.event_name != 'workflow_dispatch'"
                    + " || inputs.apply }}"
            )
        )
        #expect(
            step.contains("if [ \"$APPLY\" = true ]; then ARGS+=(--apply)")
        )
        #expect(step.contains("ARGS+=(--expect-release \"$PUBLISHED\")"))
        #expect(
            step.contains("scripts/issue-release-state \"${ARGS[@]}\"")
        )
    }
}
