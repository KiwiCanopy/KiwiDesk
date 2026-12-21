import Foundation
import Testing

/// A KiwiHub row draws only the value it compares, so a skipped
/// body is a row that truly did not change (#4016 ▸ V5-16, gui.md ▸
/// the #2783 equatable-row rule). `JumpRowRenderCountTests` counts
/// the changed values; this pins that each change is a body run.
@Suite("KiwiHub rows draw their compared value")
struct JumpRowRenderSeamTests {
    private static func squashed(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Jump/\(file)")
        ).split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("a row observes nothing and reads no model")
    func rowsObserveNothing() throws {
        for file in ["JumpRowView.swift", "JumpAppRowView.swift"] {
            let row = try Self.squashed(file)
            for needle in ["@ObservedObject", "@Bindable", "model."] {
                #expect(!row.contains(needle), "\(file): \(needle)")
            }
        }
    }

    @Test("each row is mounted equatable on the list's drawn values")
    func rowsMountEquatable() throws {
        let list = try Self.squashed("JumpPanelView+List.swift")
        #expect(list.contains("letdrawn=model.drawnRows()"))
        #expect(list.contains("row(index,drawn[index])"))
        for row in ["JumpRowView", "JumpAppRowView"] {
            let mounts = list.components(separatedBy: "\(row)(").dropFirst()
            #expect(mounts.count == 1, "\(row)")
            for mount in mounts {
                // The mount's own call closes before its modifier.
                let tail =
                    mount.components(separatedBy: "case.").first ?? mount
                #expect(tail.contains(".equatable()"), "\(row)")
            }
        }
    }
}
