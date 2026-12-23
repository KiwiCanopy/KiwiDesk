import Foundation
import Testing

/// Every `Process()` in the sources, by file and count (#4015). A
/// tool whose output is read goes through `ToolRun.capture`: a
/// spawn that waits for the exit before it drains the pipe
/// deadlocks once the child fills it, which no suite sees while the
/// output is short. The needle does not see `Process.run(…)`,
/// `Process.init()` or `posix_spawn`; those are review's.
@Suite("Tool runs share one spawn (#4015)", .tags(.census))
struct ToolSpawnCensusTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    private static let allowed: [String: Int] = [
        "ToolRun.swift": 1,
        // Never waits: it reports the exit back.
        "ExecLauncher.swift": 1,
        // Writes the child's stdin; its output is the terminal's.
        "CLIWatch.swift": 1,
        // Reads no output.
        "MCPDesktopExtension+Install.swift": 1,
    ]

    @Test("no source file spawns a process beside ToolRun")
    func oneSpawn() throws {
        let sites = try SourceScan.targetTrees(
            under: Self.root.appendingPathComponent("Sources")
        ).flatMap {
            try SourceScan.identifierSites(of: "Process" + "()", under: $0)
        }
        let found = Dictionary(
            grouping: sites,
            by: { $0.file.lastPathComponent }
        ).mapValues(\.count)
        #expect(
            found == Self.allowed,
            "read a tool's output through ToolRun.capture"
        )
    }
}
