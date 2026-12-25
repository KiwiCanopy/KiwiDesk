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
        for (file, text) in try Self.sources() {
            let reads = ["KiwiHubSide.allCases", "JumpScope.allCases"]
                .map { text.components(separatedBy: $0).count - 1 }
                .reduce(0, +)
            if reads > 0 { found[file, default: 0] += reads }
        }
        #expect(found == Self.allowed.mapValues(\.count))
    }

    /// `Self.allCases` inside the type's own extensions reads them
    /// too: `KiwiCore+KiwiHub.swift` names them, and finds the side a
    /// name or a Lua opens.
    @Test("the type's own extensions read all of its cases there alone")
    func selfReads() throws {
        var found: [String: Int] = [:]
        for (file, text) in try Self.sources()
        where text.contains("extensionKiwiHubSide")
            || text.contains("extensionJumpScope")
        {
            found[file] = text.components(separatedBy: "allCases").count - 1
        }
        #expect(found == ["KiwiCore+KiwiHub.swift": 3, "JumpScope.swift": 0])
    }

    /// `rawValue` would let a held-back side through (#4167).
    @Test("a name becomes a side through init(named:) alone")
    func names() throws {
        let raw = ["KiwiHubSide", "JumpScope"].flatMap {
            ["\($0)(rawValue:", "\($0).init(rawValue:"]
        }
        var named = 0
        for (file, text) in try Self.sources() {
            for needle in raw { #expect(!text.contains(needle), "\(file)") }
            named += text.components(separatedBy: "KiwiHubSide(named:").count
            named -= 1
        }
        #expect(named > 0)
    }

    /// The panel's own doors refuse no side; Core's does.
    @Test("only Core's door opens the panel on a side")
    func oneDoor() throws {
        var found: [String: Int] = [:]
        for (file, text) in try Self.sources() {
            let calls = ["jumpPanel?.toggle", "jumpPanel?.show"]
                .map { text.components(separatedBy: $0).count - 1 }
                .reduce(0, +)
            if calls > 0 { found[file] = calls }
        }
        #expect(found == ["AppDelegate+KiwiHub.swift": 2])
    }

    /// Every source file's name and its text without comments or
    /// white space.
    private static func sources() throws -> [(String, String)] {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources")
        return try SourceScan.censusSources(under: root).map {
            (
                $0.lastPathComponent,
                try SourceScan.strippedSource(at: $0)
                    .split(whereSeparator: \.isWhitespace).joined()
            )
        }
    }
}
