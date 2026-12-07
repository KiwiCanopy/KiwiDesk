import Foundation
import Testing

/// #3809's wiring that no behaviour suite reaches by revert: every
/// overlay's `FollowSource` call hands the window's size through
/// its manager's `followedSize`, and every retile a user's resize
/// door runs names the windows it sized. A door in a file outside
/// `doors` is outside this net; that is review's.
@Suite("Overlay follows the window: census (#3809)")
struct FollowWindowCensusTests {
    private static let core = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDeskCore")

    /// The managers whose overlays follow a window.
    private static let managers = [
        "Borders/BorderManager+Sync.swift",
        "Borders/StickyMarkManager.swift",
        "Borders/OverflowMarkManager.swift",
    ]

    /// The user's resize doors: the verb and the drag's settle.
    private static let doors = [
        "Commands/KiwiCore+Resize.swift",
        "Tiling/KiwiCore+MouseResizeEnd.swift",
    ]

    /// The argument lists of every `needle` call in `file`,
    /// comments stripped.
    private func calls(
        of needle: String,
        in file: String
    ) throws -> [String] {
        let url = Self.core.appendingPathComponent(file)
        let text = Array(
            SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
        )
        return SourceScan.callSites(in: text, for: needle)
            .compactMap { site in
                guard var cursor = site.paren else { return nil }
                return SourceScan.balanced(
                    text,
                    from: &cursor,
                    open: "(",
                    close: ")"
                )
            }
    }

    @Test("Every overlay follow and sync hands the window's size")
    func overlaysTakeTheSize() throws {
        for file in Self.managers {
            let args =
                try calls(of: ".renderFrame", in: file)
                + calls(of: "FollowSource.syncFrame", in: file)
            #expect(args.count == 2, "\(file): \(args.count) calls")
            for arg in args {
                #expect(
                    arg.contains("observed: followedSize("),
                    "\(file): \(arg)"
                )
            }
        }
    }

    @Test("Every retile a resize door runs names what it sized")
    func doorsNameTheirWindows() throws {
        var total = 0
        for file in Self.doors {
            let args = try calls(of: "retile", in: file)
            total += args.count
            for arg in args {
                #expect(
                    arg.contains("userResized: Set(space.windows)"),
                    "\(file): \(arg)"
                )
            }
        }
        #expect(total >= 3)
    }

    @Test("Every engine pass the core runs forwards what was resized")
    func retileForwardsTheSet() throws {
        let args = try calls(
            of: ".retile",
            in: "App/KiwiCore+Retile.swift"
        ).filter { $0.contains("state: state") }
        #expect(args.count >= 2)
        for arg in args {
            #expect(arg.contains("userResized: userResized"), "\(arg)")
        }
    }
}
