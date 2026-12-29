import Foundation
import Testing

@testable import KiwiDesk

/// Every Settings page ends clear of the floating save pill (#2688)
/// and numbers its items for the root's arrival (#4152 ▸ Ruling 7):
/// each section root's scroll content is one `SettingsPageColumn`,
/// which takes `settingsPageBottom()`, and none pads its own bottom.
/// Source scans, off the main actor.
@Suite("Settings page bottom")
struct SettingsPageBottomTests {
    private static func sections() throws -> [(String, String)] {
        let dir = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings/Sections")
        return try FileManager.default
            .contentsOfDirectory(atPath: dir.path)
            .filter { $0.hasSuffix(".swift") }
            .map { name in
                let source = try String(
                    contentsOf: dir.appendingPathComponent(name),
                    encoding: .utf8
                )
                return (
                    name,
                    SourceScan.stripComments(source)
                        .split(whereSeparator: \.isWhitespace)
                        .joined()
                )
            }
    }

    /// One column per page scroll view, counted per file, so a
    /// page that drops it reds even while another page keeps it.
    @Test("every section scroll view ends with the pill's room")
    func everyPageTakesTheInset() throws {
        let files = try Self.sections()
        let pages = files.filter { $0.1.contains("ScrollView{") }
        #expect(pages.count > 10)
        for (name, source) in pages {
            // Shortcuts keeps its lazy list, inset by hand, until
            // lane 5 rebuilds it.
            let inset =
                name == "ShortcutsSection.swift"
                ? ".settingsPageBottom()" : "SettingsPageColumn"
            #expect(
                source.occurrences(of: "ScrollView{")
                    == source.occurrences(of: inset),
                Comment(rawValue: "\(name) scroll views vs insets")
            )
        }
        // The column brings the room it stands for.
        let column = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Settings/SettingsPageColumn.swift"
            )
        )
        #expect(
            column.filter { !$0.isWhitespace }.contains(
                "ArrivalColumn(spacing:spacing){content}"
                    + ".padding(.horizontal,SettingsMetrics.paneInset)"
                    + ".settingsPageBottom()"
            )
        )
        // The room, and what keeps keyboard focus clear of the pill
        // (#4429); Simple is one page of its own.
        for (file, needle) in [
            (
                "SettingsPageBottom.swift",
                "content.padding(.bottom,"
                    + "SettingsMetrics.savePillClearance)"
                    + ".background{FocusInView()}.focusSection()"
            ),
            ("SimpleScreen.swift", ".settingsPageBottom()"),
        ] {
            let source = try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/" + file
                    )
            )
            .filter { !$0.isWhitespace }
            #expect(source.contains(needle), Comment(rawValue: file))
        }
        for (name, source) in files {
            #expect(
                !source.contains(".padding([.horizontal,.bottom],"),
                Comment(rawValue: "\(name) pads its own bottom")
            )
        }
    }
}
