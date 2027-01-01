import Foundation
import Testing

@testable import KiwiDesk

/// Which overlay panels span macOS Desktops. A window's overlay
/// joins every Desktop only while the Desktop reach carries its
/// window (#1145): a single-Desktop panel would strand on the
/// origin (device-observed 2026-09-01), and a spanning one stands
/// on screen through every Desktop switch's slide (#2149). A
/// source scan, because a headless suite cannot order a panel onto
/// a Space.
@Suite("Overlay panels span Desktops only where they follow")
struct StickyOverlaySpanTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// The `panel.collectionBehavior = [...]` literal of `file`.
    private func behaviorLiteral(_ file: String) throws -> String? {
        let url = Self.root.appendingPathComponent(file)
        let source = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        .filter { !$0.isWhitespace }
        return source.components(
            separatedBy: "panel.collectionBehavior=["
        )
        .dropFirst().first?
        .components(separatedBy: "]").first
    }

    /// A mark told to span before its panel exists builds it
    /// spanning, or it stays on the Desktop it was built on.
    @Test(
        "a mark built while carried spans from the start",
        arguments: ["StickyMarkOverlay", "OverflowMarkOverlay"]
    )
    func builtSpanning(file: String) throws {
        let source = SourceScan.stripComments(
            try String(
                contentsOf: Self.root.appendingPathComponent(
                    "Sources/KiwiDeskCore/Borders/\(file).swift"
                ),
                encoding: .utf8
            )
        )
        #expect(
            source.filter { !$0.isWhitespace }.contains(
                "ifspans{panel.collectionBehavior"
                    + ".insert(.canJoinAllSpaces)}"
            )
        )
    }

    /// A sticky window stays on its Desktop unless the reach is on
    /// (#4233), and its mark with it.
    @Test("the sticky mark is built on one Desktop, spans when carried")
    func markSpansOnlyWhenCarried() throws {
        let borders = "Sources/KiwiDeskCore/Borders/"
        let literal = try behaviorLiteral(borders + "StickyMarkOverlay.swift")
        #expect(literal != nil)
        #expect(literal?.contains(".canJoinAllSpaces") == false)
        func code(_ file: String) throws -> String {
            SourceScan.stripComments(
                try String(
                    contentsOf: Self.root.appendingPathComponent(file),
                    encoding: .utf8
                )
            )
        }
        let core = try code(
            "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks.swift"
        )
        #expect(core.contains("spans: carried.contains(window.id)"))
        let manager = try code(borders + "StickyMarkManager.swift")
        #expect(manager.contains("overlay.setSpans(spec.spans)"))
        let setSpans = try #require(
            SourceScan.declarationBody(
                after: "func setSpans(",
                in: try code(borders + "StickyMarkOverlay+Spans.swift")
            )
        )
        #expect(setSpans.contains("insert(.canJoinAllSpaces)"))
        #expect(setSpans.contains("remove(.canJoinAllSpaces)"))
        #expect(setSpans.contains("panel.orderOut(nil)"))
        #expect(setSpans.contains("oweOrder()"))
    }

    /// A KiwiVision plate dims a whole screen whichever Desktop it
    /// shows, so it joins every Desktop (#2103).
    @Test("a KiwiVision plate joins all Spaces")
    func plateJoinsAllSpaces() throws {
        let literal = try behaviorLiteral(
            "Sources/KiwiDeskCore/Vision/VisionPlate.swift"
        )
        #expect(literal?.contains(".canJoinAllSpaces") == true)
        #expect(literal?.contains(".transient") == true)
    }

    /// A cell plate stands over its window's cell (#3808), so it
    /// stays on that window's Desktop and slides away with it.
    @Test("a cell plate stays on its window's Desktop")
    func cellPlateStaysOnItsDesktop() throws {
        let literal = try behaviorLiteral(
            "Sources/KiwiDeskCore/Borders/CellPlateOverlay.swift"
        )
        #expect(literal != nil)
        #expect(literal?.contains(".canJoinAllSpaces") == false)
        #expect(literal?.contains(".transient") == true)
    }

    /// An overflow mark rides a run's edge window (#2235), so it
    /// takes the ring's rule: on its window's Desktop, every
    /// Desktop only while that window is carried.
    @Test("an overflow mark is built on one Desktop, spans when carried")
    func overflowMarkSpansOnlyWhenCarried() throws {
        let literal = try behaviorLiteral(
            "Sources/KiwiDeskCore/Borders/OverflowMarkOverlay.swift"
        )
        #expect(literal != nil)
        #expect(literal?.contains(".canJoinAllSpaces") == false)
        #expect(literal?.contains(".transient") == true)
        let core = SourceScan.stripComments(
            try String(
                contentsOf: Self.root.appendingPathComponent(
                    "Sources/KiwiDeskCore/App/KiwiCore+OverflowMarks.swift"
                ),
                encoding: .utf8
            )
        )
        #expect(core.contains("spans: carried.contains(mark.anchor)"))
        let manager = SourceScan.stripComments(
            try String(
                contentsOf: Self.root.appendingPathComponent(
                    "Sources/KiwiDeskCore/Borders/OverflowMarkManager.swift"
                ),
                encoding: .utf8
            )
        )
        #expect(manager.contains("overlay.setSpans(spec.spans)"))
        // Leaving the span re-homes the panel: ordered out, a stack
        // owed, so the next order lands it on the shown Desktop.
        let overlay = SourceScan.stripComments(
            try String(
                contentsOf: Self.root.appendingPathComponent(
                    "Sources/KiwiDeskCore/Borders/OverflowMarkOverlay.swift"
                ),
                encoding: .utf8
            )
        )
        let setSpans = try #require(
            SourceScan.declarationBody(after: "func setSpans(", in: overlay)
        )
        #expect(setSpans.contains("remove(.canJoinAllSpaces)"))
        #expect(setSpans.contains("panel.orderOut(nil)"))
        #expect(setSpans.contains("hasOrdered = false"))
    }

    @Test("the ring is built on one Desktop and spans when carried")
    func ringSpansOnlyWhenCarried() throws {
        let literal = try behaviorLiteral(
            "Sources/KiwiDeskCore/Borders/AppKitBorderOverlay.swift"
        )
        #expect(literal != nil)
        #expect(literal?.contains(".canJoinAllSpaces") == false)
        let core = SourceScan.stripComments(
            try String(
                contentsOf: Self.root.appendingPathComponent(
                    "Sources/KiwiDeskCore/App/KiwiCore+Borders.swift"
                ),
                encoding: .utf8
            )
        )
        #expect(core.contains("spansDesktops: carried.contains(spec.window)"))
        // The Desktop is read at the frame the ring is drawn at.
        #expect(core.contains("frame: spec.frame,"))
        #expect(core.contains("desktop: shownDesktop(at: spec.frame)"))
        let sync = SourceScan.stripComments(
            try String(
                contentsOf: Self.root.appendingPathComponent(
                    "Sources/KiwiDeskCore/Borders/BorderManager+Sync.swift"
                ),
                encoding: .utf8
            )
        )
        let handler = SourceScan.stripComments(
            try String(
                contentsOf: Self.root.appendingPathComponent(
                    "Sources/KiwiDeskCore/Profiles/KiwiCore+Desktops.swift"
                ),
                encoding: .utf8
            )
        )
        #expect(
            handler.contains(
                "let snapshot = stampedDesktopSnapshot()\n"
                    + "        desktopMemory.fileShown(snapshot)"
            )
        )
        #expect(
            sync.filter { !$0.isWhitespace }.contains(
                "overlay.place(spansDesktops:spec.spansDesktops,"
                    + "desktop:spec.desktop)"
            )
        )
    }
}
