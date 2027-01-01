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
        for file in [
            "JumpRowView.swift", "JumpAppRowView.swift",
            "ClipboardRowView.swift", "JumpMoreRowView.swift",
        ] {
            let row = try Self.squashed(file)
            let needles = [
                "@ObservedObject", "@Bindable", "@EnvironmentObject",
                "model.", "JumpInput", "input.",
            ]
            for needle in needles {
                #expect(!row.contains(needle), "\(file): \(needle)")
            }
        }
    }

    @Test("each row is mounted equatable on the list's drawn values")
    func rowsMountEquatable() throws {
        let list = try Self.squashed("JumpPanelView+List.swift")
        #expect(list.contains("letdrawn=model.drawnRows()"))
        #expect(list.contains("row(index,drawn[index])"))
        for row in ["JumpRowView", "JumpAppRowView", "JumpMoreRowView"] {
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

    /// The panel's own body: its file, the naming caption and the
    /// list's frame, up to the rows' own view.
    private static func panelBody() throws -> String {
        let list = try squashed("JumpPanelView+List.swift")
        let frame =
            list.components(separatedBy: "structJumpRowsList").first ?? ""
        return try squashed("JumpPanelView.swift")
            + squashed("JumpPanelView+Naming.swift") + frame
    }

    @Test("the panel's body reads no held key and no pointer lift")
    func panelReadsNoInput() throws {
        let panel = try Self.panelBody()
        let needles = [
            "input.", "model.commandHeld", "model.shiftHeld",
            "model.optionHeld", "model.pressedModifiers",
            "model.staleModifiers", "model.heldModifiers",
            "model.hover", "model.drawnRows(", "model.namesNewWindow(",
            "model.pickModifiers(", "model.rowFacts(",
        ]
        for needle in needles {
            // A name needle counts whole: `model.hoverRow(` is the
            // door, not a read of `model.hover`.
            let whole = needle.last?.isLetter == true
            let reads = panel.components(separatedBy: needle).dropFirst()
                .filter { !whole || !($0.first?.isLetter ?? false) }
            #expect(reads.isEmpty, "\(needle)")
        }
        // The views that do read them are mounted from the body.
        #expect(panel.contains("JumpRowsList(model:model)"))
        #expect(panel.contains("JumpPanelFooter(model:model)"))
    }
}
