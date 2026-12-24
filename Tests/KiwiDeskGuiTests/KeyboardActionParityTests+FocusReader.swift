import Foundation
import Testing

extension KeyboardActionParityTests {
    /// With the value read in a row's own body, floating Settings
    /// on Simple froze the app (#4256). A test window did not
    /// reproduce that, so this holds the shape: one reader, an
    /// empty leaf.
    @Test("only an empty leaf reads the focused row")
    func onlyALeafReadsTheFocusedRow() throws {
        let gui = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var readers: [String] = []
        for file in try SourceScan.censusSources(under: gui) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let name = file.lastPathComponent
            let squashed = source.filter { !$0.isWhitespace }
            readers += Array(
                repeating: name,
                count: squashed.occurrences(
                    of: "@FocusedValue(\\.rowActionFocus)"
                )
            )
            guard name == "ContextShortcut.swift" else { continue }
            #expect(
                squashed.contains(
                    "structRowFocusReader:View{"
                        + "letcatcher:RowChordCatcher.Token"
                        + "@FocusedValue(\\.rowActionFocus)"
                        + "privatevarcurrent"
                        + "varbody:someView{Color.clear.onChange("
                )
            )
        }
        #expect(
            readers == ["ContextShortcut.swift"],
            "read the focused row in RowFocusReader alone (#4256)"
        )
    }
}
