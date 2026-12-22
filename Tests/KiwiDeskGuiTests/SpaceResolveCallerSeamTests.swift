import Foundation
import Testing

/// The total space→display resolve re-places every Space from the
/// pins, which reverts a `move_space_to_display`, so only a screen
/// change, a profile apply, a config or Settings apply, a screen
/// setup's claim, boot and the #634 reset may call it (#3578,
/// profiles-screens.md ▸ "A hand move holds through a door that changes no
/// screen"). Every other door takes `resolveSpaceDisplays(of:)`.
///
/// Pinned by count per file, so a site added or removed reds on
/// arrival. The needle is `resolveSpaceDisplays(` not followed by
/// an `of:` label, so a `mainID:` spelling counts and the scoped
/// door's calls do not; the scoped door's own declaration
/// (`of spaces:`) counts in its file. `finishArrangementApply`,
/// the arrangement doors' shared tail, runs the total resolve, so
/// its callers are pinned the same way (#4009). Fails open for a
/// total resolve reached through any other wrapper, which is
/// review's.
@Suite("Total space resolve callers", .tags(.census))
struct SpaceResolveCallerSeamTests {
    /// Every file that may spell the total resolve, declarations
    /// included.
    private let callers: [String: Int] = [
        "Profiles/KiwiCore+SpaceDisplays.swift": 2,
        "Profiles/KiwiCore+RestoreFollow.swift": 1,
        "Profiles/KiwiCore+MonitorChange.swift": 2,
        "Profiles/KiwiCore+MonitorSettle.swift": 1,
        "Profiles/KiwiCore+MonitorSetClaim.swift": 1,
        // The New Screen Setup window's Later on the live profile,
        // a screen setup's arrangement (#3644).
        "Profiles/KiwiCore+NewScreenArrangement.swift": 1,
        "Profiles/KiwiCore+HeldSpaceBoot.swift": 1,
        "App/KiwiCore+PlaceholderSpace.swift": 1,
    ]

    /// Every file that may spell the shared tail, its declaration
    /// included: a profile apply, a composed apply, a config or
    /// Settings apply and the #634 reset.
    private let tailCallers: [String: Int] = [
        "Profiles/KiwiCore+RestoreFollow.swift": 1,
        "Profiles/KiwiCore+ProfileResolution.swift": 2,
        "App/KiwiCore+GuiConfig.swift": 1,
        "App/KiwiCore+Reset.swift": 1,
    ]

    private static let total = try! NSRegularExpression(
        pattern: #"resolveSpaceDisplays\((?!\s*of\s*:)"#
    )

    private static let tail = try! NSRegularExpression(
        pattern: #"finishArrangementApply\("#
    )

    private static func hits(
        of needle: NSRegularExpression,
        in source: String
    ) -> Int {
        needle.numberOfMatches(
            in: source,
            range: NSRange(source.startIndex..., in: source)
        )
    }

    private func counts(
        of needle: NSRegularExpression
    ) throws -> [String: Int] {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let prefix = root.path + "/"
        var counts: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let key = String(file.path.dropFirst(prefix.count))
            let source = try SourceScan.strippedSource(at: file)
            let hits = Self.hits(of: needle, in: source)
            if hits > 0 { counts[key] = hits }
        }
        return counts
    }

    @Test("The total resolve is reached from its ruled doors alone")
    func totalResolveHasRuledCallers() throws {
        try expectPinned(
            counts(of: Self.total),
            to: callers,
            spelling: "the total resolve"
        )
    }

    @Test("The shared tail is reached from its ruled doors alone")
    func sharedTailHasRuledCallers() throws {
        try expectPinned(
            counts(of: Self.tail),
            to: tailCallers,
            spelling: "finishArrangementApply"
        )
    }

    private func expectPinned(
        _ found: [String: Int],
        to pinned: [String: Int],
        spelling what: String
    ) {
        #expect(!found.isEmpty)
        for (file, count) in found.sorted(by: { $0.key < $1.key }) {
            let unlisted =
                "\(file) spells \(what) \(count)× — a door "
                + "that changes no screen takes resolveSpaceDisplays"
                + "(of:); a ruled one owes profiles-screens.md and an "
                + "entry here"
            #expect(pinned[file] == count, Comment(rawValue: unlisted))
        }
        for (file, expected) in pinned {
            let vanished =
                "\(file) no longer spells \(what) "
                + "\(expected)× — re-pin or drop its entry"
            #expect(found[file] == expected, Comment(rawValue: vanished))
        }
    }
}
