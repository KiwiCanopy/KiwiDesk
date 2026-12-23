import Foundation
import Testing

/// The clipboard key lives in the developer's real login keychain,
/// so production reaches it from one file and no test reaches it
/// at all (#4167): a suite that did would read or delete the key
/// of the history they use. A test takes `FakeClipboardKeys`.
///
/// It matches names: a keychain call through another API
/// (`SecKeychain*`, a spawned `security`) is outside it, and so is
/// the live store built as `.init(`.
@Suite("The clipboard's keychain touch stays in its file", .tags(.census))
struct ClipboardKeychainSeamTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let keychainFile = "ClipboardKeyStore.swift"

    // Split so this file never matches its own scan.
    private static let calls = [
        "SecItem" + "Add", "SecItem" + "CopyMatching",
        "SecItem" + "Delete", "SecItem" + "Update",
    ]
    private static let liveStore = "Clipboard" + "Keychain("

    private func files(naming needle: String, in tree: String) throws
        -> Set<String>
    {
        Set(
            try SourceScan.identifierSites(
                of: needle,
                under: Self.root.appendingPathComponent(tree)
            ).map { $0.file.lastPathComponent }
        )
    }

    @Test("Keychain calls sit in one production file")
    func oneFile() throws {
        var found: Set<String> = []
        for call in Self.calls {
            for tree in ["Sources/KiwiDeskCore", "Sources/KiwiDesk"] {
                found.formUnion(try files(naming: call, in: tree))
            }
        }
        #expect(found == [Self.keychainFile])
    }

    @Test("No test builds the live key store or a keychain call")
    func noTest() throws {
        let trees = SourceScan.targetTrees(
            under: Self.root.appendingPathComponent("Tests")
        )
        try #require(!trees.isEmpty)
        for tree in trees {
            for needle in Self.calls + [Self.liveStore] {
                let sites = try SourceScan.identifierSites(
                    of: needle,
                    under: tree
                )
                #expect(
                    sites.isEmpty,
                    "\(sites.map(\.site).joined(separator: ", "))"
                )
            }
        }
    }

    /// The live store's needle has a site to find, or a rename
    /// would leave `noTest` looking for nothing.
    @Test("The live store's needle still names the type")
    func needleNamesTheType() throws {
        let file = Self.root.appendingPathComponent(
            "Sources/KiwiDeskCore/Clipboard/\(Self.keychainFile)"
        )
        let source = try SourceScan.strippedSource(at: file)
        #expect(
            source.contains("struct \(Self.liveStore.dropLast()):")
        )
    }
}
