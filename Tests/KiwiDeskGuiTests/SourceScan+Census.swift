import Foundation
import Testing

extension Tag {
    /// A suite that reads a source tree, so a change to a file no
    /// `--filter` names can red it; the local gate runs every one
    /// (#4013, the `verify-gate` skill).
    @Tag static var census: Self
}

extension SourceScan {
    /// A root outside the repo's `Sources` and `Tests` trees.
    struct NotASourceTree: Error, CustomStringConvertible {
        let root: URL
        var description: String {
            "\(root.path) is outside Sources and Tests"
        }
    }

    /// Every `.swift` file under `root` — `Sources`, `Tests` or any
    /// directory in either — through `swiftSources(under:)`. The
    /// door for a tree scan (#4013): a suite calling it, or
    /// `targetTrees(under:)`, carries `.census`, and only such a
    /// suite does (`CensusTagTests`). The Core twin is `CensusScan`.
    static func censusSources(under root: URL) throws -> [URL] {
        let trees: Set<String> = ["Sources", "Tests"]
        guard
            root.standardizedFileURL.pathComponents
                .contains(where: trees.contains)
        else { throw NotASourceTree(root: root) }
        return try swiftSources(under: root)
    }

    /// `censusSources(under:)` as paths relative to `root`.
    static func censusPaths(under root: URL) throws -> [String] {
        let prefix = root.path.count + 1
        return try censusSources(under: root).map {
            String($0.path.dropFirst(prefix))
        }
    }
}
