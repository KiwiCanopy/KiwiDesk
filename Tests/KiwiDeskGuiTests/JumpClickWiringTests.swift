import Foundation
import Testing

@testable import KiwiDesk

/// KiwiHub's views reach the model's click doors and hand the lift
/// the real selection (#2365): `JumpHoverTests` drives the model,
/// which stays green on a view calling past it.
@Suite("KiwiHub click wiring", .tags(.census))
struct JumpClickWiringTests {
    private static func squashed(_ file: String) throws -> String {
        try SourceScan.blankedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Jump/" + file)
        ).split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("a click takes the select-then-act doors")
    func clicksSelectFirst() throws {
        let panel =
            try Self.squashed("JumpPanelView.swift")
            + Self.squashed("JumpPanelView+List.swift")
        #expect(
            panel.contains(
                "onActivate:{pickinmodel.clickRow(index,pick:pick)}"
            )
        )
        #expect(panel.contains("onApply:{model.clickItem($0)}"))
        // Nothing outside the model calls past them.
        let jump = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Jump")
        let files = try SourceScan.censusSources(under: jump)
        #expect(files.count > 5)
        for file in files
        where !file.lastPathComponent.hasPrefix("JumpModel") {
            let source = try SourceScan.blankedSource(at: file)
                .split(whereSeparator: \.isWhitespace).joined()
            #expect(!source.contains("applyView("), "\(file)")
            #expect(!source.contains("onPick("), "\(file)")
        }
    }

    @Test("the lift is handed the item's real selection")
    func liftReadsTheSelection() throws {
        let panel =
            try Self.squashed("JumpPanelView.swift")
            + Self.squashed("JumpModel+DrawnRows.swift")
        #expect(
            panel.contains(
                "JumpHover.lifts(.row(index),hover:hover,"
                    + "selected:index==list.selection,clickable:true)"
            )
        )
        #expect(panel.contains("input:model.input,layer:model.layerKeys,"))
        // ⇧'s and ⌥'s line follow the one derived row (#2808).
        #expect(
            panel.contains(
                "letacted=JumpHover.actedRow(hover:hover,"
                    + "selection:list.selection)"
            )
        )
        #expect(panel.contains("ownsShift:index==acted,"))
        #expect(panel.contains("ownsOption:index==acted,"))
        let side = try Self.squashed("JumpViewSide.swift")
        #expect(
            side.contains(
                "JumpHover.lifts(.item(item.pick),hover:input.hover,"
                    + "selected:isSelected(line,index),"
            )
        )
        #expect(
            side.occurrences(of: "isLifted:isLifted(item,") == 2
        )
    }

    /// Each view draws its lift on `isLifted` and nothing else.
    @Test("each view draws the lift on its flag")
    func viewsDrawTheLift() throws {
        for (file, flag) in [
            ("JumpRowView.swift", "drawn.isLifted"),
            ("JumpLayoutTile.swift", "isLifted"),
        ] {
            let source = try Self.squashed(file)
            let branch = source.range(of: "}elseif\(flag){")
            let fill = source.range(of: ".fill(paint.rowHover)")
            #expect(source.occurrences(of: "}elseif\(flag){") == 1)
            #expect(
                source.occurrences(of: ".fill(paint.rowHover)") == 1
            )
            #expect(
                (branch?.upperBound).map { b in
                    fill.map { $0.lowerBound > b } ?? false
                } ?? false,
                "\(file)"
            )
        }
        let chip = try Self.squashed("ViewChip.swift")
        #expect(
            chip.occurrences(
                of: ".fill(isLifted?paint.fill(paint.chipHover):"
            )
                == 1
        )
    }

    @Test("leaving an item reaches the model")
    func hoverEndIsWired() throws {
        for file in [
            "JumpRowView.swift", "JumpMoreRowView.swift",
            "JumpLayoutTile.swift", "ViewChip.swift",
        ] {
            let source = try Self.squashed(file)
            #expect(
                source.occurrences(
                    of: "ifcase.active=phase{onHover()}else{onHoverEnd()}"
                ) == 1,
                "\(file)"
            )
        }
        let panel =
            try Self.squashed("JumpPanelView.swift")
            + Self.squashed("JumpPanelView+List.swift")
        #expect(panel.contains("onHoverEnd:{model.endHover(.row(index))}"))
        #expect(panel.contains("onHoverEnd:{model.endHover(.item($0))}"))
        let side = try Self.squashed("JumpViewSide.swift")
        #expect(
            side.occurrences(of: "onHoverEnd:{onHoverEnd(item.pick)}") == 2
        )
    }
}
