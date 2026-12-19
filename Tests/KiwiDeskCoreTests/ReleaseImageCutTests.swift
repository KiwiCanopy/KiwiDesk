import Foundation
import Testing

/// `release.sh` refuses to cut, in either phase and before the
/// stamp, unless the release image is committed on the tree it
/// tags, or `--no-image` says the release goes without one. Read
/// as text, like `ReleaseGateSkipTests`: it holds the refusal's
/// shape, not that a run reaches it.
@Suite("Release image cut")
struct ReleaseImageCutTests {
    private static func read(_ name: String) throws -> String {
        try String(
            contentsOf: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/\(name)"),
            encoding: .utf8
        )
    }

    @Test("the cut refuses a release without its image")
    func cutRefusesWithoutImage() throws {
        let release = try Self.read("release.sh")
        // The default arms the refusal; a 1 here disarms it.
        #expect(release.contains("\nNO_IMAGE=0\n"))
        #expect(release.contains("--no-image) NO_IMAGE=1 ;;"))
        // Committed, not on disk: an untracked file passes `-f`.
        let check = "elif ! git cat-file -e \"HEAD:$IMAGE\""
        let refusal = try #require(release.range(of: check))
        #expect(!release.contains("[ ! -f \"$IMAGE\" ]"))
        let tail = release[refusal.upperBound...]
        let fi = try #require(tail.range(of: "\nfi\n"))
        #expect(tail[..<fi.lowerBound].contains("exit 1"))
        let stamp = try #require(release.range(of: "# 2. Stamp"))
        #expect(refusal.lowerBound < stamp.lowerBound)
    }

    /// `changelog-sync` owns where release images live; the cut
    /// checks the same folder or it refuses, or passes, on a stale
    /// path.
    @Test("the cut checks changelog-sync's image folder")
    func pathMatchesTheSync() throws {
        let release = try Self.read("release.sh")
        let sync = try Self.read("changelog-sync")
        #expect(
            sync.contains(
                "IMAGES_DIR = ROOT / \"site\" / \"public\" / \"releases\""
            )
        )
        #expect(
            release.contains(
                "IMAGE=\"site/public/releases/$VERSION.png\""
            )
        )
    }
}
