import Foundation
import Testing

/// The live Space order is each Space's place (#4530), so it has one
/// door, `StateCoordinator.orderSpaces`: a second one would push the
/// Spaces it does not know behind the rest, as every load once did.
/// Matched as patterns, since the formatter breaks a call over lines.
///
/// Blind to a write through a copy of the array handed back whole;
/// the property's own file is where that would have to land.
@Suite("Space order seam (#4530)", .tags(.census))
struct SpaceOrderSeamTests {
    private static let orderWrite =
        #"\border\s*(?:=(?!=)|\.\s*"#
        + #"(?:append|insert|remove|swapAt|move|sort\s*[({]))"#

    /// Per pattern, the files that may hold it and how often.
    private let allowed: [String: [String: Int]] = [
        #"\.\s*arrange\s*\(\s*naming"#: [
            "State/StateCoordinator+SpaceOrder.swift": 1
        ],
        #"\.\s*sortInPlace\s*\("#: [
            "Profiles/KiwiCore+TemporarySpaces.swift": 1
        ],
        // A write of the property: made, dropped, merged, sorted.
        Self.orderWrite: [
            "State/WorkspaceManager.swift": 2,
            "State/WorkspaceManager+Order.swift": 2,
        ],
    ]

    @Test("Only the order's own files write it")
    func oneDoor() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let prefix = root.path + "/"
        var found: [String: [String: Int]] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let path = String(file.path.dropFirst(prefix.count))
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            for pattern in allowed.keys {
                // `order` names other lists outside these files.
                guard
                    pattern != Self.orderWrite
                        || path.hasPrefix("State/WorkspaceManager")
                else { continue }
                let regex = try NSRegularExpression(pattern: pattern)
                let hits = regex.numberOfMatches(
                    in: source,
                    range: NSRange(source.startIndex..., in: source)
                )
                if hits > 0 { found[pattern, default: [:]][path] = hits }
            }
        }
        #expect(found == allowed)
    }
}
