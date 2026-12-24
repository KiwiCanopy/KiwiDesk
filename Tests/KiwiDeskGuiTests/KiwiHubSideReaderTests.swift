import Foundation
import Testing

@testable import KiwiDesk

/// Who may read every side of KiwiHub rather than the ones that are
/// on (#4166): a reader of `allCases` draws or names a side the
/// person turned off, and nothing else would red.
@Suite("KiwiHub's sides are read through the core", .tags(.census))
struct KiwiHubSideReaderTests {
    /// File name to its reads and why each wants every side.
    private static let allowed: [String: (count: Int, why: String)] = [
        "KiwiHubSides.swift": (2, "the resolver itself"),
        "KeybindingManager+KiwiHubSides.swift": (1, "the sides that are off"),
        "KeybindingCatalog.swift": (1, "an off side keeps its row"),
        "JumpPanelController+Shortcuts.swift": (1, "chords by side"),
        "JumpModel.swift": (1, "the value before the core's"),
        "JumpPanelChrome.swift": (1, "the value before the model's"),
        "OnboardingKeys.swift": (1, "the value before the core's"),
        "OnboardingGestures.swift": (1, "the value before the core's"),
        "OnboardingGestures+Mouse.swift": (1, "the value before the core's"),
    ]

    @Test("every read of all the sides is on the list")
    func readers() throws {
        var found: [String: Int] = [:]
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources")
        for file in try SourceScan.censusSources(under: root) {
            let text = try SourceScan.strippedSource(at: file)
                .split(whereSeparator: \.isWhitespace).joined()
            let reads = ["KiwiHubSide.allCases", "JumpScope.allCases"]
                .map { text.components(separatedBy: $0).count - 1 }
                .reduce(0, +)
            if reads > 0 { found[file.lastPathComponent, default: 0] += reads }
        }
        #expect(found == Self.allowed.mapValues(\.count))
    }

    /// `Self.allCases` inside the type's own extension reads them too.
    @Test("the panel's side type steps through a list it is given")
    func noSelfRead() throws {
        let text = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Jump/JumpScope.swift"
                )
        )
        #expect(text.contains("func stepped("))
        #expect(!text.contains("allCases"))
    }
}
