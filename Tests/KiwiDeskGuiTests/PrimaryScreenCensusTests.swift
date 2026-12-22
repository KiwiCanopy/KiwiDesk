import Foundation
import Testing

/// A fixture takes the host's screen as `NSScreen.screens.first`,
/// the primary at the origin (#4228). `NSScreen.main` is the screen
/// with keyboard focus: with a second one attached, a Space filed
/// there can be judged against bounds pinned on the primary. Asking
/// only whether a screen exists (`NSScreen.main != nil`) stays,
/// since both answer alike. Residue: an implicit `.main` on an
/// `NSScreen?`, `NSScreen.self.main`, and a Core helper that reads
/// the focus screen itself.
@Suite("Fixtures name the primary screen", .tags(.census))
struct PrimaryScreenCensusTests {
    /// `NSScreen.main`, or `ScreenList`'s two doors to it, read for
    /// the screen itself, a member wrapped onto its own line too.
    private static let focusRead =
        #"\b(?:NSScreen\s*\.\s*main|ScreenList\s*\.\s*main(?:OrFirst)?)\b"#
        + #"(?!\s*(?:!=|==)\s*nil)"#

    private func focusReads(in text: String) throws -> Int {
        try NSRegularExpression(pattern: Self.focusRead)
            .numberOfMatches(
                in: text,
                range: NSRange(text.startIndex..., in: text)
            )
    }

    @Test("no fixture takes the screen with keyboard focus")
    func fixturesNameThePrimary() throws {
        let tests = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Tests")
        var asked = 0
        for tree in SourceScan.targetTrees(under: tests) {
            let files = try SourceScan.censusSources(under: tree)
            #expect(files.count > 100, "\(tree.path) scanned nothing")
            for file in files {
                let text = try SourceScan.blankedSource(at: file)
                guard
                    text.contains("NSScreen")
                        || text.contains("ScreenList")
                else { continue }
                asked += text.contains("NSScreen.main") ? 1 : 0
                #expect(
                    try focusReads(in: text) == 0,
                    "\(file.lastPathComponent)"
                )
            }
        }
        // The existence checks prove the scan sees the spelling.
        #expect(asked > 0)
    }

    /// The scan's own shapes, both ways.
    @Test(
        "the focus-read scan reads its shapes",
        arguments: [
            ("let s = try #require(NSScreen.main)", 1),
            ("let s = NSScreen\n    .main?.frame", 1),
            ("NSScreen.main ?? NSScreen.screens.first", 1),
            ("guard let s = NSScreen.main else { return }", 1),
            ("let s = NSScreen.main\n    use(s)", 1),
            ("NSScreen.main\n    != nil", 0),
            (".enabled(if: NSScreen.main != nil)", 0),
            ("let s = NSScreen.screens.first", 0),
            ("NSScreen.mainScreenHeight", 0),
            ("let s = ScreenList.main?.frame", 1),
            ("let s = try #require(ScreenList.mainOrFirst)", 1),
            ("try #require(ScreenList.mainOrFirst != nil)", 0),
            ("ScreenList.override = [screen]", 0),
        ]
    )
    func focusReadShapes(source: String, expected: Int) throws {
        #expect(try focusReads(in: source) == expected, "\(source)")
    }
}
