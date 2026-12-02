import Foundation
import Testing

/// A look card's Core chrome is handed in already built, and a
/// settings change under the open picker hands a new view (#3777).
/// The hosts' `makeNSView` returns the view it was first given and
/// their `updateNSView` swaps nothing, so each host carries its
/// view's identity, or the card keeps the old bars and rings while
/// its windows move under them.
@Suite("Look card chrome hosts remount (#3777)")
struct LookCardChromeHostTests {
    private static var scene: URL {
        SourceScan.repoRoot(from: #filePath).appendingPathComponent(
            "Sources/KiwiDesk/LookPicker/LookCardScene.swift"
        )
    }

    /// The scene's source, comments out and whitespace gone.
    private static func squeezed() throws -> String {
        try SourceScan.strippedSource(at: scene)
            .filter { !$0.isWhitespace }
    }

    @Test("each host carries its view's identity")
    func hostsCarryIdentity() throws {
        let source = try Self.squeezed()
        #expect(!source.isEmpty)
        for (host, value) in [
            ("LookCardShelfHost(shelf:shelf)", "shelf"),
            ("LookCardRingsHost(rings:rings)", "rings"),
        ] {
            let start = try #require(source.range(of: host))
            // The host's own modifier chain: up to the next view.
            let chain = source[start.upperBound...].prefix { $0 != "}" }
            #expect(
                chain.contains(".id(ObjectIdentifier(\(value)))"),
                "\(host) remounts on a new view"
            )
        }
    }
}
