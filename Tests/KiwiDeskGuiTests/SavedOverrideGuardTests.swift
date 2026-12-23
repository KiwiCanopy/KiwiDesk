import Foundation
import Testing

/// A test that saves a process-wide override reads it before it sets
/// its own (#4222). A `static let`, a file-scope one and a `lazy var`
/// are read first at the restore, so they save the test's fake and
/// leave it installed until the next test core.
/// `HeldSpaceHomecomingTests` left two undrawn screens behind that
/// way, which `AreaDragCrossingTests` met in a run AppKit's trap
/// ended. Residue: a lazy store filled by a closure or a call.
@Suite("A saved override is read before the set", .tags(.census))
struct SavedOverrideGuardTests {
    /// A static, lazy or column-0 binding, a tuple included, whose
    /// value is an override read, alone or first in a tuple or array.
    private static let lazySave = try! NSRegularExpression(
        pattern: #"(?:\b(?:static|lazy)\s+(?:[\w()]+\s+)*?"#
            + #"|^(?:[@\w()]+ )*)(?:let|var)\s+"#
            + #"(?:\w+|\([^()=]*\))\s*(?::[^={}]*)?=\s*"#
            + #"[(\[]?\s*(?:\w+\s*:\s*)?"#
            + #"[\w.]+\s*\.\s*\w*[oO]verride\b"#,
        options: .anchorsMatchLines
    )

    private func lazySaves(in text: String) -> Int {
        Self.lazySave.numberOfMatches(
            in: text,
            range: NSRange(text.startIndex..., in: text)
        )
    }

    @Test("no test saves an override in a lazy binding")
    func noLazySave() throws {
        let tests = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Tests")
        for tree in SourceScan.targetTrees(under: tests) {
            let files = try SourceScan.censusSources(under: tree)
            #expect(files.count > 100, "\(tree.path) scanned nothing")
            for file in files {
                let count = lazySaves(
                    in: try SourceScan.blankedSource(at: file)
                )
                #expect(count == 0, "\(file.lastPathComponent)")
            }
        }
    }

    /// The scan's own shapes, both ways.
    @Test(
        "the lazy-save scan reads its shapes",
        arguments: [
            ("    private static let saved = ScreenList.override", 1),
            ("    static let m: (() -> ID)? = Displays.mainIDOverride", 1),
            ("    static let saved =\n        ScreenList.override", 1),
            ("    static let s = ScreenList\n        .override", 1),
            ("    static let s = [ScreenList.override]", 1),
            ("    static let (a, b) = (List.override, 1)", 1),
            ("    private lazy var saved = ScreenList.override", 1),
            ("    static private let s = ScreenList.override", 1),
            ("    static let s = (list: ScreenList.override, n: 1)", 1),
            ("private let saved = ScreenList.override", 1),
            ("@MainActor private let saved = ScreenList.override", 1),
            ("        let saved = ScreenList.override", 0),
            ("    private let saved = ScreenList.override", 0),
            ("    static let ready = ScreenList.overridden", 0),
        ]
    )
    func lazySaveShapes(source: String, expected: Int) {
        #expect(lazySaves(in: source) == expected, "\(source)")
    }
}
