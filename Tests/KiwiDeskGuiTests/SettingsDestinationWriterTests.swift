import Foundation
import Testing

/// The page Settings shows has two writers (#4152): the one door a
/// user's navigation takes, `navigate(to:)`, and the one repair,
/// `settleLanding()`. A third write skips either the root or the
/// #18 refusal.
@Suite("Settings page writers (#4152)", .tags(.census))
struct SettingsDestinationWriterTests {
    @Test("only the door and the repair write the page")
    func twoWriters() throws {
        // A write of `destination`, bare or through `self.`,
        // `model.` or `self.model.`, never `==`; a binding
        // (`$model.destination`, never a closure's `$0`) counts
        // as a write. Trades: another receiver name
        // (`m.destination =`) is review's.
        let write =
            #/(?:^|[^\w.])(?:self\.)?(?:model\.)?destination\s*=(?!=)/#
        let binding = #/\$[A-Za-z_](?:\w*\.)+destination\b/#
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let files = try SourceScan.censusSources(under: root)
        // A scan that read nothing would pass (#635).
        #expect(files.count > 50)
        var sites: [String: Int] = [:]
        for file in files {
            let text = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let hits = text.split(separator: "\n").filter { line in
                (line.contains(write) || line.contains(binding))
                    && !line.contains("let destination")
                    && !line.contains("var destination")
            }.count
            if hits > 0 { sites[file.lastPathComponent] = hits }
        }
        #expect(
            sites == [
                "SettingsModel+Converge.swift": 1,
                "SettingsModel+Show.swift": 1,
            ]
        )
    }
}
