import Foundation
import Testing

extension Tag {
    /// A suite that reads a source tree, so a change to a file no
    /// `--filter` names can red it; the local gate runs every one
    /// (#4013, the `verify-gate` skill).
    @Tag static var census: Self
}

/// The Core target's door for a tree scan (#4013): a suite
/// calling it carries `.census`, and only such a suite does
/// (`CensusTagTests`). The Gui twin is `SourceScan.censusSources`.
enum CensusScan {
    /// A tree outside `Sources` and `Tests`, or no directory.
    struct NotATree: Error, CustomStringConvertible {
        let tree: String
        var description: String {
            "\(tree) is outside Sources and Tests, or it moved"
        }
    }

    /// Every `.swift` file under `tree` — `"Sources"`, `"Tests"`
    /// or a directory in either, relative to the repo root — as
    /// its path relative to `tree` and its URL: the files the Gui
    /// twin's `SourceScan.swiftSources(under:)` lists, in no order.
    static func sources(
        under tree: String
    ) throws -> [(path: String, url: URL)] {
        let parts = tree.split(separator: "/")
        let root = scriptFixtureRepoRoot().appendingPathComponent(tree)
        var isDirectory: ObjCBool = false
        guard
            let first = parts.first,
            ["Sources", "Tests"].contains(first),
            FileManager.default.fileExists(
                atPath: root.path,
                isDirectory: &isDirectory
            ), isDirectory.boolValue,
            let walker = FileManager.default.enumerator(atPath: root.path)
        else { throw NotATree(tree: tree) }
        var files: [(path: String, url: URL)] = []
        while let path = walker.nextObject() as? String {
            guard path.hasSuffix(".swift") else { continue }
            files.append((path, root.appendingPathComponent(path)))
        }
        return files
    }
}
