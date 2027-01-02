import Foundation
import Testing

/// A drop is judged by the pointer and the frame `DragCoordinator`
/// answers with, since a modifier grab's drop runs in its release's
/// own turn, when the live pointer and the app lag it. So the live
/// reads stay inside that type, and the door that skips the settle
/// has the one caller that saw the release. A read spelled another
/// way, as `NSEvent.mouseLocation`, is outside this census.
@Suite("Drag drop reader census", .tags(.census))
struct DragDropReaderCensusTests {
    private static let allowed: [String: [String]] = [
        "cursorLocation(": ["DragCoordinator.swift"],
        "liveFrame(": ["DragCoordinator.swift"],
        "drag.drop(": ["KiwiCore+ModifierGrab.swift"],
    ]

    @Test("the live reads and the early drop keep their one home")
    func oneHome() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let files = try SourceScan.censusSources(under: root)
        var found: [String: Set<String>] = [:]
        for file in files {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            for needle in Self.allowed.keys where source.contains(needle) {
                found[needle, default: []].insert(file.lastPathComponent)
            }
        }
        for (needle, homes) in Self.allowed {
            #expect(found[needle] == Set(homes), "\(needle)")
        }
    }
}
